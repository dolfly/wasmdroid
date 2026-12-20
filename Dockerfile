# wasmdroid self-hosted image: the local server (local/run.mjs, Node >= 22, no packages) behind an nginx that adds
# HTTPS + basic auth, so a browser on the LAN can open it (the page needs a secure context; the page's own relay
# address is baked in as ws://127.0.0.1:8497/wisp/, so through this entry the phone in the page has no internet).
#
# Build (CI does this; nothing is built on the server):
#   docker build -t ghcr.io/dolfly/wasmdroid:dev .
# The release's default files (page, Android image, the 1080 x 4 CPUs phone, ~1.3 GB) are downloaded and SHA-256
# checked at build time by running local/run.mjs once; they are baked in at /opt/wasmdroid/local-data.
#
# Run (see deploy/compose.yaml):
#   -p 192.168.144.131:8498:8443   the HTTPS entry
#   -v .../ssl:/etc/nginx/ssl:ro     cert.pem + key.pem
#   -v .../htpasswd:/etc/nginx/htpasswd:ro
#   -v .../local-data:/data/local-data  optional; seeded from the baked copy on first start
#   WASMDROID_DATA_DIR=/data/local-data

FROM node:22-bookworm-slim

# nginx: the HTTPS + basic auth entry. apache2-utils: htpasswd, for making the password file on the server.
RUN apt-get update \
	&& apt-get install -y --no-install-recommends nginx apache2-utils ca-certificates openssl \
	&& rm -rf /var/lib/apt/lists/* /etc/nginx/sites-enabled/default

WORKDIR /app
COPY local/ local/
COPY worker/ worker/
COPY deploy/ deploy/
RUN chmod +x deploy/entrypoint.sh deploy/fetch-release.sh \
	&& cp deploy/nginx.conf /etc/nginx/conf.d/wasmdroid.conf \
	# The config is checked with a throwaway certificate (the real one is a mount at run time).
	&& mkdir -p /etc/nginx/ssl \
	&& openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=build \
		-keyout /etc/nginx/ssl/key.pem -out /etc/nginx/ssl/cert.pem 2>/dev/null \
	&& nginx -t && rm -rf /etc/nginx/ssl

# The release's files, downloaded once and checked against local/release.json, then moved out of /app/local-data
# (which is a symlink to the data directory at run time).
# One layer: the files are fetched into /app/local-data (where run.mjs expects them) and moved in the same RUN, so
# they are stored once.
RUN mkdir -p /opt/wasmdroid \
	&& ./deploy/fetch-release.sh /app/local-data \
	&& mv /app/local-data /opt/wasmdroid/local-data \
	&& chown -R 1000:1000 /opt/wasmdroid/local-data

# 8443: nginx (HTTPS, basic auth). 8497: the local server, on 127.0.0.1 inside the container only.
EXPOSE 8443
ENV WASMDROID_DATA_DIR=/app/local-data
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
	CMD ["node", "-e", "fetch('http://127.0.0.1:8497/').then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
ENTRYPOINT ["/app/deploy/entrypoint.sh"]
