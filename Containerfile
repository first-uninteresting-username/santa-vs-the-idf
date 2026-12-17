# Web runtime image for Santa vs the IDF.
# Build context: repository root, after `./scripts/build_web.sh` has produced build/web/.

FROM docker.io/library/nginx:1.29.8-alpine

COPY deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY build/web/ /usr/share/nginx/html/

EXPOSE 8080
