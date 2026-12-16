#!/usr/bin/env bash
# rex-report.sh — Send a zero-intrusion Worker -> Manager report via Rex native OSC 7501
# (Program Status Protocol, record id="rex-team"). Never touches Manager's terminal input box.
#
# Usage:
#   rex-report.sh [--state done|working|blocked|error|idle] [--from <role_id>] <message...>
#   printf '%s' "message" | rex-report.sh [--state done] [--from <role_id>]
#
# Environment:
#   REX_BLOCK      Required (set automatically by Rex in every terminal pane).
#   REX_TEAM_ROLE  Default sender role_id when --from is omitted.

set -euo pipefail

state="done"
from_role="${REX_TEAM_ROLE:-worker}"

usage() {
  cat >&2 <<'EOF'
Usage: rex-report.sh [--state done|working|blocked|error|idle] [--from <role_id>] [message...]
EOF
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --state)
      [[ $# -ge 2 ]] || usage
      state="$2"
      shift 2
      ;;
    --from)
      [[ $# -ge 2 ]] || usage
      from_role="$2"
      shift 2
      ;;
    -h|--help)
      usage
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "rex-report.sh: unknown option: $1" >&2
      usage
      ;;
    *)
      break
      ;;
  esac
done

case "$state" in
  done|working|blocked|error|idle) ;;
  *)
    echo "rex-report.sh: invalid state '$state' (expected: done|working|blocked|error|idle)" >&2
    exit 2
    ;;
esac

if [[ -z "${REX_BLOCK:-}" ]]; then
  echo "rex-report.sh: REX_BLOCK is not set (must run inside a Rex pane)" >&2
  exit 1
fi

if [[ $# -gt 0 ]]; then
  raw_msg="$*"
elif [[ ! -t 0 ]]; then
  raw_msg="$(cat)"
elif [[ "$state" == "idle" ]]; then
  raw_msg=""
else
  echo "rex-report.sh: message is required (as arguments or stdin)" >&2
  exit 2
fi

# Resolve the Rex pane's actual PTY device (even when invoked from an agent tool subshell
# running on a separate child PTY).
proc_json="$(rex block call -b "$REX_BLOCK" process)"
tty_dev=""
while IFS= read -r pid; do
  [[ -n "$pid" && "$pid" != "null" ]] || continue
  t="$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ' || true)"
  if [[ -n "$t" && "$t" != "??" && -w "/dev/$t" ]]; then
    tty_dev="/dev/$t"
    break
  fi
done < <(printf '%s' "$proc_json" | jq -r '
  [
    .foreground.pid,
    (.ancestors[]?.pid),
    .child.pid
  ] | map(select(. != null)) | unique[]
')

if [[ -z "$tty_dev" ]]; then
  echo "rex-report.sh: failed to locate writable Rex PTY for block $REX_BLOCK" >&2
  exit 1
fi

# Sanitize single-line UTF-8, strip C0/DEL/C1 control characters (required by OSC 7501),
# enforce UTF-8-safe byte caps (title <= 180B, msg <= 1900B), and base64-encode.
encode_field() {
  local text="$1"
  local max_bytes="$2"
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$text" "$max_bytes" <<'PY'
import base64, re, sys

text = sys.argv[1]
max_bytes = int(sys.argv[2])

# Collapse CR/LF/tabs to spaces, strip control chars (U+0000-001F, U+007F-009F).
text = re.sub(r'[\r\n\t]+', ' ', text)
text = ''.join(ch for ch in text if not (ord(ch) < 0x20 or 0x7F <= ord(ch) <= 0x9F))
text = re.sub(r'  +', ' ', text).strip()

raw = text.encode('utf-8')
if len(raw) > max_bytes:
    suffix = '…'.encode('utf-8')
    budget = max(0, max_bytes - len(suffix))
    trimmed = raw[:budget].decode('utf-8', errors='ignore').encode('utf-8')
    raw = trimmed + suffix

print(base64.b64encode(raw).decode('ascii'), end='')
PY
  else
    printf '%s' "$text" \
      | tr '\r\n\t' '   ' \
      | LC_ALL=C tr -d '\000-\037\177' \
      | sed -E 's/  +/ /g; s/^ //; s/ $//' \
      | head -c "$max_bytes" \
      | base64 | tr -d '\r\n'
  fi
}

if [[ "$state" == "idle" && -z "$raw_msg" ]]; then
  printf '\033]7501;id=rex-team:state=idle\033\\' > "$tty_dev"
  echo "[rex-report] cleared status (state=idle) on $REX_BLOCK"
  exit 0
fi

title_b64="$(encode_field "$from_role" 180)"
msg_b64="$(encode_field "$raw_msg" 1900)"

if [[ -z "$msg_b64" ]]; then
  echo "rex-report.sh: message is empty after normalization" >&2
  exit 2
fi

printf '\033]7501;id=rex-team:state=%s:app=rex-team:title=%s:msg=%s\033\\' \
  "$state" "$title_b64" "$msg_b64" > "$tty_dev"

echo "[rex-report] sent ($state) from $from_role ($REX_BLOCK) via Rex OSC 7501"
