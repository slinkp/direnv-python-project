#!/usr/bin/env bash
# Regenerate requirements.txt from requirements-minimal.txt in the project venv.
# See README.md (Dependencies).

set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
MINIMAL="$ROOT/requirements-minimal.txt"
LOCKFILE="$ROOT/requirements.txt"

if [[ ! -f $MINIMAL ]]; then
  echo "Missing $MINIMAL" >&2
  exit 1
fi

PIP=""
if [[ -n ${VIRTUAL_ENV:-} && -x $VIRTUAL_ENV/bin/pip ]]; then
  PIP="$VIRTUAL_ENV/bin/pip"
else
  local_pip=""
  shopt -s nullglob
  for candidate in "$ROOT"/.direnv/python-*/bin/pip; do
    if [[ -x $candidate ]]; then
      local_pip=$candidate
      break
    fi
  done
  shopt -u nullglob
  if [[ -n $local_pip ]]; then
    PIP=$local_pip
  elif command -v pip3 >/dev/null 2>&1; then
    PIP=$(command -v pip3)
  elif command -v pip >/dev/null 2>&1; then
    PIP=$(command -v pip)
  fi
fi

if [[ -z $PIP ]]; then
  echo "No pip found (activate the project venv or use direnv)" >&2
  exit 1
fi

echo "Using $PIP"
"$PIP" install -r "$MINIMAL"
"$PIP" freeze > "$LOCKFILE"
echo "Wrote $LOCKFILE ($(wc -l < "$LOCKFILE" | tr -d ' ') packages)"
