# syntax=docker/dockerfile:1
# The base is linux/amd64, matching the deployment target. Change this digest
# deliberately and run both the fresh and retained-volume tests before release.
ARG BASE_IMAGE=pgrouting/pgrouting:18-3.6-4.0@sha256:3fb0c568d1ff5c9bd9c7039aa982529d386ac5b254a6116187562c5840adc29f
FROM ${BASE_IMAGE} AS builder

# The headers must match the server of the base: MobilityDB built against 18.7
# headers did not load in 18.3 (2026-12-22, undefined DatumGetHeapTupleHeader).
# The live index keeps recent versions only, so the archive supplies the rest.
RUN sed 's|/apt.postgresql.org/|/apt-archive.postgresql.org/|; s|-pgdg main.*|-pgdg-archive main|' \
        /etc/apt/sources.list.d/pgdg.list > /etc/apt/sources.list.d/pgdg-archive.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential cmake ca-certificates \
        "postgresql-server-dev-18=$(dpkg-query -W -f '${Version}' postgresql-18)" \
        libgeos-dev=3.13.1-1 libproj-dev=9.6.0-1 libjson-c-dev=0.18+ds-1 libgsl-dev=2.8+dfsg-5 \
    && rm -rf /var/lib/apt/lists/*

ADD --checksum=sha256:2851c322a6250d7502d91817d9e4a4fb56715c403c1eeb5aa32990041b076dfe \
    https://codeload.github.com/MobilityDB/MobilityDB/tar.gz/refs/tags/v1.3.0 /src/mobilitydb.tar.gz
RUN tar -xzf /src/mobilitydb.tar.gz -C /src \
    && cmake -S /src/MobilityDB-1.3.0 -B /src/build \
        -DCMAKE_BUILD_TYPE=Release -DNPOINT=ON -DCBUFFER=OFF -DPOSE=OFF -DRGEO=OFF \
    && cmake --build /src/build --parallel 4 \
    && DESTDIR=/out cmake --install /src/build

FROM ${BASE_IMAGE}
ARG IMAGE_REVISION=unreleased
ARG IMAGE_VERSION=18-3.6-4.0-1.3-r1
LABEL org.opencontainers.image.title="postgres-spatial" \
      org.opencontainers.image.description="PostgreSQL 18 with PostGIS, pgRouting and MobilityDB" \
      org.opencontainers.image.source="https://github.com/monad-wireless/postgres-spatial" \
      org.opencontainers.image.version="${IMAGE_VERSION}" \
      org.opencontainers.image.revision="${IMAGE_REVISION}"

RUN apt-get update \
    && apt-get install -y --no-install-recommends libgsl28=2.8+dfsg-5 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=builder /out/usr/share/postgresql/18/extension/ /usr/share/postgresql/18/extension/
COPY --from=builder /out/usr/lib/postgresql/18/lib/ /usr/lib/postgresql/18/lib/
COPY --from=builder /src/MobilityDB-1.3.0/LICENSE.txt /usr/share/doc/mobilitydb/LICENSE.txt
COPY --from=builder /src/mobilitydb.tar.gz /usr/share/doc/mobilitydb/source-v1.3.0.tar.gz
COPY sql/enable-extensions.sql /usr/local/share/postgres-spatial/enable-extensions.sql
COPY sql/enable-extensions.sql /docker-entrypoint-initdb.d/30-spatial.sql

# Command-line settings also apply when PGDATA already exists. Init scripts do
# not. Preserve these settings if a deployment overrides the command.
CMD ["postgres", "-c", "shared_preload_libraries=postgis-3", "-c", "max_locks_per_transaction=128"]
