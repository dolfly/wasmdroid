#!/bin/bash
# Starts the local server (local/run.mjs) as the container's user. Nothing else runs in the container.
#
# WASMDROID_DATA_DIR: where the release's files live (a volume, writable by the container's user). Empty:
# /app/local-data, inside the container. On the first start with a volume, the files baked into the image are
# copied into it (the page's zip, the Android image, the default phone); the other phones are downloaded there
# when the page asks for them.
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
fi
rm -f /app/local-data
ln -s "$DATA" /app/local-data

echo "wasmdroid: local server on 127.0.0.1:8497 inside the container; data $DATA"
exec node local/run.mjs --relay-log "${WASMDROID_RELAY_LOG:-$DATA/relay.log}"
