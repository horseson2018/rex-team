#!/usr/bin/env bash
# rex-msg.sh — Send a clean single-line team message to a Rex worker pane and press Enter.
#
# Usage:
#   rex-msg.sh [--delay SECONDS] [--no-enter] [--allow-manager] <target_block_id> <message...>
#   printf '%s' "message" | rex-msg.sh [--delay SECONDS] [--no-enter] <target_block_id>
#
# Safety & Reliability:
#   - Refuses to send to $REX_BLOCK (prevents an agent from typing into its own pane).
#   - Refuses to send to $REX_TEAM_MANAGER_BLOCK unless --allow-manager is passed
#     (protects the Manager pane where the user types; workers must use rex-report.sh instead).
#   - Acquires a lightweight per-target mkdir lock so concurrent senders never interleave
#     text into the same pane's input box.
#   - Flattens newlines and carriage returns into single spaces so TUI agents do not
#     misinterpret embedded newlines as premature submits or broken pastes.
#   - Uses stdin for `rex send` so messages starting with `-` are never parsed as flags.

set -euo pipefail

delay="${REX_MSG_DELAY:-}"
post_enter_delay="${REX_MSG_POST_DELAY:-0.2}"
lock_timeout="${REX_MSG_LOCK_TIMEOUT:-15}"
send_enter=1
allow_manager=0
delay_explicit=0

usage() {
  cat >&2 <<'EOF'
Usage: rex-msg.sh [--delay SECONDS] [--no-enter] [--allow-manager] <target_block_id> [message...]
EOF
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --delay)
      [[ $# -ge 2 ]] || usage
      delay="$2"
      delay_explicit=1
      shift 2
      ;;
    --no-enter)
      send_enter=0
      shift
      ;;
    --allow-manager)
      allow_manager=1
      shift
      ;;
    -h|--help)
      usage
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "rex-msg.sh: unknown option: $1" >&2
      usage
      ;;
    *)
      break
      ;;
  esac
done

[[ $# -ge 1 ]] || usage
target="$1"
shift

if [[ -z "$target" ]]; then
  echo "rex-msg.sh: target_block_id is empty" >&2
  exit 2
fi

if [[ -n "${REX_BLOCK:-}" && "$target" == "$REX_BLOCK" ]]; then
  echo "rex-msg.sh: refusing to send message to own pane (\$REX_BLOCK=$REX_BLOCK)" >&2
  exit 1
fi

if [[ "$allow_manager" -eq 0 && -n "${REX_TEAM_MANAGER_BLOCK:-}" && "$target" == "$REX_TEAM_MANAGER_BLOCK" ]]; then
  echo "rex-msg.sh: refusing to type into Manager pane ($target) to protect user input; use rex-report.sh to report to Manager instead." >&2
  exit 1
fi

if [[ $# -gt 0 ]]; then
  raw_msg="$*"
elif [[ ! -t 0 ]]; then
  raw_msg="$(cat)"
else
  echo "rex-msg.sh: message is required (as arguments or stdin)" >&2
  exit 2
fi

# Flatten CR/LF/tabs to single spaces and trim leading/trailing whitespace.
clean_msg="$(printf '%s' "$raw_msg" | tr '\r\n\t' '   ' | sed -E 's/  +/ /g; s/^ //; s/ $//')"

if [[ -z "$clean_msg" ]]; then
  echo "rex-msg.sh: message is empty after normalization" >&2
  exit 2
fi

# Per-target portable mkdir lock to serialize concurrent sends to the same pane.
lock_root="${TMPDIR:-/tmp}/rex-team-locks"
mkdir -p "$lock_root" 2>/dev/null || true
chmod 700 "$lock_root" 2>/dev/null || true
safe_target="$(printf '%s' "$target" | tr -c 'A-Za-z0-9._-' '_')"
lock_dir="$lock_root/${safe_target}.lock"
lock_acquired=0

release_lock() {
  if [[ "$lock_acquired" -eq 1 ]]; then
    rm -rf "$lock_dir" 2>/dev/null || true
  fi
}
trap release_lock EXIT INT TERM

start_ts=$(date +%s)
while ! mkdir "$lock_dir" 2>/dev/null; do
  now_ts=$(date +%s)
  # Reclaim stale lock if holder PID is gone or lock is older than lock_timeout.
  if [[ -f "$lock_dir/pid" ]]; then
    holder_pid="$(cat "$lock_dir/pid" 2>/dev/null || true)"
    if [[ -n "$holder_pid" ]] && ! kill -0 "$holder_pid" 2>/dev/null; then
      rm -rf "$lock_dir" 2>/dev/null || true
      continue
    fi
  fi
  if (( now_ts - start_ts >= lock_timeout )); then
    rm -rf "$lock_dir" 2>/dev/null || true
    continue
  fi
  sleep 0.1
done
lock_acquired=1
printf '%s\n' "$$" > "$lock_dir/pid" 2>/dev/null || true

printf '%s' "$clean_msg" | rex send -b "$target"

if [[ "$send_enter" -eq 1 ]]; then
  if [[ "$delay_explicit" -eq 0 && -z "$delay" ]]; then
    # Give TUI agents (e.g. Codex) slightly more time to finish bracketed-paste handling on long messages.
    if (( ${#clean_msg} >= 400 )); then
      delay="0.55"
    else
      delay="0.25"
    fi
  fi
  sleep "$delay"
  rex send-key -b "$target" enter
  sleep "$post_enter_delay"
fi
