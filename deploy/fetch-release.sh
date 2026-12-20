#!/bin/bash
# Downloads the release's default files into $1 (the data directory) by running local/run.mjs once until it is
# serving, then stopping it: the same download, size and SHA-256 checks as a real run. Later runs download nothing.
# Usage: deploy/fetch-release.sh <data dir>
set -euo pipefail
DATA="${1:?data dir}"
LOG="$(mktemp)"
node local/run.mjs >"$LOG" 2>&1 &
PID=$!
trap 'kill "$PID" 2>/dev/null || true; rm -f "$LOG"' EXIT
for _ in $(seq 1 900); do # 30 min at most
	if ! kill -0 "$PID" 2>/dev/null; then
		echo "local/run.mjs stopped before serving:" >&2
		cat "$LOG" >&2
		exit 1
	fi
	if grep -q "wasmdroid runs on" "$LOG"; then
		grep -E "checked|Downloading|runs on" "$LOG"
		du -sh "$DATA"
		exit 0
	fi
	sleep 2
done
echo "local/run.mjs did not start serving in time:" >&2
tail -20 "$LOG" >&2
exit 1
