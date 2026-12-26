FROM debian:trixie-20261218-slim AS build
ARG FLUTTER_VERSION=3.50.3
ARG FLUTTER_SHA256=2e33e549e2dc61593bad95296ca55da2bae072c2d84e9c010d80a982037364ce
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils && rm -rf /var/lib/apt/lists/*
ADD --checksum=sha256:${FLUTTER_SHA256} https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz /tmp/flutter.tar.xz
RUN tar -xJf /tmp/flutter.tar.xz -C /opt && rm /tmp/flutter.tar.xz && git config --system --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
WORKDIR /src
COPY app/pubspec.yaml app/pubspec.lock app/l10n.yaml ./
COPY app/lib/l10n lib/l10n
COPY app/packages/cgg_api/pubspec.yaml packages/cgg_api/
RUN flutter pub get --enforce-lockfile
COPY app/ ./
RUN flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL=/api/v1
# Flutter's old service worker would remove the one of the push notifications.
RUN grep -qxF '_flutter.loader.load();' build/web/flutter_bootstrap.js

FROM nginx:1.30.9-alpine3.24-slim
COPY build/nginx.conf /etc/nginx/nginx.conf
COPY --from=build /src/build/web /usr/share/nginx/html
USER 101
EXPOSE 8080
