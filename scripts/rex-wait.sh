#!/usr/bin/env python3
"""
rex-wait.sh — Manager's zero-intrusion receiver for Worker -> Manager reports
via Rex native Program Status (OSC 7501, record id="rex-team") and `rex events`.

Usage:
  rex-wait.sh --now
  rex-wait.sh --snapshot [--blocks id1,id2,...] [--json]
  rex-wait.sh [--timeout 300] [--since <RFC3339>] [--blocks id1,id2,...]
              [--count 1] [--states done,blocked,error,working] [--json]

Exit codes:
  0   Report(s) received (or snapshot printed)
  124 Timed out before receiving --count matching reports
  1/2 Error or invalid arguments
"""

import argparse
import datetime as dt
import json
import os
import select
import subprocess
import sys
import time


def parse_rfc3339(ts: str) -> dt.datetime:
    # Handle trailing 'Z' and fractional nanoseconds (>6 digits) on older Python.
    s = ts.strip()
    if s.endswith("Z"):
        s = s[:-1] + "+00:00"
    if "." in s:
        head, tail = s.split(".", 1)
        # Split fractional digits from timezone offset
        tz_idx = None
        for i, ch in enumerate(tail):
            if ch in "+-":
                tz_idx = i
                break
        if tz_idx is not None:
            frac, tz = tail[:tz_idx], tail[tz_idx:]
            frac = (frac + "000000")[:6]
            s = f"{head}.{frac}{tz}"
        else:
            frac = (tail + "000000")[:6]
            s = f"{head}.{frac}"
    return dt.datetime.fromisoformat(s)


def run_json(cmd: list[str]) -> object:
    proc = subprocess.run(cmd, capture_output=True, text=True, check=True)
    return json.loads(proc.stdout)


def get_tab_worker_blocks(manager_block: str) -> list[str]:
    info = run_json(["rex", "block", "inspect", manager_block, "--json"])
    window_id = info.get("block", {}).get("window_id")
    blocks = run_json(["rex", "block", "ls", "--json", "--short=false"])
    if isinstance(blocks, dict):
        blocks = blocks.get("blocks", [])
    result = []
    for b in blocks:
        bid = b.get("id") or b.get("block_id")
        if not bid or bid == manager_block:
            continue
        if window_id and b.get("window_id") != window_id:
            continue
        result.append(bid)
    return result


def fetch_team_record(block_id: str) -> dict | None:
    try:
        data = run_json(["rex", "block", "call", "-b", block_id, "program_status"])
    except subprocess.CalledProcessError:
        return None
    for rec in data.get("records", []):
        if rec.get("id") == "rex-team":
            return rec
    return None


def format_report(block_id: str, rec: dict, as_json: bool) -> str:
    payload = {
        "block_id": block_id,
        "from": rec.get("title") or "worker",
        "state": rec.get("state") or "unknown",
        "updated_at": rec.get("updated_at") or "",
        "msg": rec.get("msg") or "",
    }
    if as_json:
        return json.dumps(payload, ensure_ascii=False)
    return (
        f"[REPORT from={payload['from']} state={payload['state']} "
        f"block={payload['block_id']} at={payload['updated_at']}] {payload['msg']}"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Wait for or snapshot Rex team worker reports.")
    parser.add_argument("--now", action="store_true", help="Print current UTC RFC 3339 timestamp and exit.")
    parser.add_argument("--snapshot", action="store_true", help="Snapshot current rex-team reports and exit.")
    parser.add_argument("--blocks", default="", help="Comma-separated worker block IDs (default: all other blocks in current tab).")
    parser.add_argument("--since", default="", help="Only accept reports with updated_at > SINCE (RFC 3339).")
    parser.add_argument("--states", default="done,blocked,error,working", help="Comma-separated states to match (default: done,blocked,error,working).")
    parser.add_argument("--count", type=int, default=1, help="Number of reports to wait for before exiting (default: 1).")
    parser.add_argument("--timeout", type=float, default=300.0, help="Seconds to wait before timing out (0 = no timeout, default: 300).")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Output NDJSON lines.")
    args = parser.parse_args()

    if args.now:
        print(dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z"))
        return 0

    manager_block = os.environ.get("REX_BLOCK", "").strip()
    if not manager_block:
        print("rex-wait.sh: REX_BLOCK is not set (must run inside a Rex pane)", file=sys.stderr)
        return 1

    if args.blocks.strip():
        target_blocks = [b.strip() for b in args.blocks.split(",") if b.strip()]
    else:
        target_blocks = get_tab_worker_blocks(manager_block)

    target_set = set(target_blocks)
    allowed_states = {s.strip() for s in args.states.split(",") if s.strip()}
    since_dt = parse_rfc3339(args.since) if args.since.strip() else None

    if args.snapshot:
        found = 0
        for bid in target_blocks:
            rec = fetch_team_record(bid)
            if not rec:
                continue
            if rec.get("state") == "idle" and not rec.get("msg"):
                continue
            print(format_report(bid, rec, args.as_json), flush=True)
            found += 1
        if found == 0 and not args.as_json:
            print("[rex-wait] no active rex-team reports in target blocks")
        return 0

    # Check existing records first when --since is specified to eliminate dispatch->wait race.
    emitted: set[tuple[str, str]] = set()
    received = 0
    if since_dt is not None:
        for bid in target_blocks:
            rec = fetch_team_record(bid)
            if not rec:
                continue
            state = rec.get("state", "")
            updated_at = rec.get("updated_at", "")
            if state not in allowed_states or not updated_at:
                continue
            try:
                if parse_rfc3339(updated_at) > since_dt:
                    key = (bid, updated_at)
                    if key not in emitted:
                        emitted.add(key)
                        print(format_report(bid, rec, args.as_json), flush=True)
                        received += 1
                        if received >= args.count:
                            return 0
            except ValueError:
                continue

    # Stream live Rex session events without touching any terminal input box.
    proc = subprocess.Popen(
        ["rex", "events", "-s", manager_block, "--json"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
    )
    assert proc.stdout is not None
    deadline = (time.monotonic() + args.timeout) if args.timeout > 0 else None

    try:
        while True:
            wait_sec = None
            if deadline is not None:
                wait_sec = deadline - time.monotonic()
                if wait_sec <= 0:
                    print(f"[rex-wait] timeout after {args.timeout:g}s (received {received}/{args.count})", file=sys.stderr)
                    return 124

            rlist, _, _ = select.select([proc.stdout], [], [], wait_sec)
            if not rlist:
                print(f"[rex-wait] timeout after {args.timeout:g}s (received {received}/{args.count})", file=sys.stderr)
                return 124

            line = proc.stdout.readline()
            if not line:
                stderr_out = proc.stderr.read().strip() if proc.stderr else ""
                print(f"rex-wait.sh: rex events stream ended unexpectedly: {stderr_out}", file=sys.stderr)
                return 1

            try:
                ev = json.loads(line)
            except json.JSONDecodeError:
                continue

            if ev.get("type") != "session_event":
                continue
            inner = ev.get("payload", {}).get("event", {})
            if inner.get("type") != "block_event":
                continue
            bpayload = inner.get("payload", {})
            if bpayload.get("name") != "program_status_changed":
                continue

            bid = bpayload.get("block_id", "")
            if bid == manager_block:
                continue
            if target_set and bid not in target_set:
                continue

            ev_data = bpayload.get("payload", {})
            if ev_data.get("id") != "rex-team":
                continue

            rec = ev_data.get("record", {})
            state = rec.get("state", "")
            updated_at = rec.get("updated_at", "")
            if state not in allowed_states:
                continue
            if since_dt is not None and updated_at:
                try:
                    if parse_rfc3339(updated_at) <= since_dt:
                        continue
                except ValueError:
                    pass

            key = (bid, updated_at)
            if key in emitted:
                continue
            emitted.add(key)
            print(format_report(bid, rec, args.as_json), flush=True)
            received += 1
            if received >= args.count:
                return 0
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()


if __name__ == "__main__":
    raise SystemExit(main())
