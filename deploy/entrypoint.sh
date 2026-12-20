#!/bin/bash
# Starts nginx (HTTPS + basic auth, as root: it reads the mounted key) and the local server (as uid 1000).
# If either stops, the container exits so its restart policy starts it again.
#
# WASMDROID_DATA_DIR: where the release's files live (a volume). Empty: /app/local-data, inside the container.
# On the first start with a volume, the files baked into the image are copied into it (the page's zip, the Android
# image, the default phone); the other phones are downloaded there when the page asks for them.
# WASMDROID_RELAY_LOG: a file for the relay's CONNECT/REFUSED lines (default: relay.log in the data directory).
set -euo pipefail

BAKED=/opt/wasmdroid/local-data
DATA="${WASMDROID_DATA_DIR:-/app/local-data}"
if [ -n "$WASMDROID_DATA_DIR" ]; then
	mkdir -p "$DATA"
	for f in "$BAKED"/*; do
		[ -f "$f" ] || continue # site/ is unpacked from the page's zip by local/run.mjs itself
		[ -e "$DATA/$(basename "$f")" ] || cp "$f" "$DATA/"
	done
	chown -R 1000:1000 "$DATA"
fi
rm -f /app/local-data
ln -s "$DATA" /app/local-data

nginx -g "daemon off;" &
NGINX=$!
setpriv --reuid=1000 --regid=1000 --clear-groups \
	node local/run.mjs --relay-log "${WASMDROID_RELAY_LOG:-$DATA/relay.log}" &
NODE=$!

echo "wasmdroid: nginx (8443, HTTPS + basic auth) pid $NGINX; local server pid $NODE; data $DATA"
wait -n "$NGINX" "$NODE" || true
EXIT=1
echo "wasmdroid: a process stopped (exit $EXIT); the container exits so its restart policy restarts it" >&2
exit 1
