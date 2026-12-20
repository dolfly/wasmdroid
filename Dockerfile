# wasmdroid self-hosted image: just the local server (local/run.mjs, Node >= 22, no packages), on 127.0.0.1:8497
# inside the container, published by the host on one address:port. TLS, authentication and the public name are
# the reverse proxy's job (EdgeOne in front of 192.168.144.131:8498), not the image's.
#
# Build (CI does this; nothing is built on the server):
#   docker build -t ghcr.io/dolfly/wasmdroid:dev .
# The release's default files (page, Android image, the 1080 x 4 CPUs phone, ~1.3 GB) are downloaded and SHA-256
# checked at build time by running local/run.mjs once; they are baked in at /opt/wasmdroid/local-data.
#
# Run (deploy/compose.yaml): publish 8497 on one host address (WASMDROID_HOST=0.0.0.0 inside the container),
# mount a volume at /data/local-data and set WASMDROID_DATA_DIR=/data/local-data (the volume is filled from the baked copy on the first start).
# The page's own relay address is baked in as ws://127.0.0.1:8497/wisp/, so through a proxy the phone in the page
# has no internet; the page, Android and installing an APK by dragging it in do not need it.

FROM node:22-bookworm-slim

WORKDIR /app
COPY local/ local/
COPY worker/ worker/
COPY deploy/entrypoint.sh deploy/fetch-release.sh deploy/
RUN chmod +x deploy/entrypoint.sh deploy/fetch-release.sh

# One layer: the files are fetched into /app/local-data (where run.mjs expects them) and moved in the same RUN, so
# they are stored once.
RUN mkdir -p /opt/wasmdroid \
	&& ./deploy/fetch-release.sh /app/local-data \
	&& mv /app/local-data /opt/wasmdroid/local-data \
	&& chown -R 1000:1000 /opt/wasmdroid/local-data \
	&& chown 1000:1000 /app # the entrypoint puts the local-data symlink there

USER 1000:1000
EXPOSE 8497
ENV WASMDROID_DATA_DIR=/app/local-data
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
	CMD ["node", "-e", "fetch('http://127.0.0.1:8497/').then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
ENTRYPOINT ["/app/deploy/entrypoint.sh"]
