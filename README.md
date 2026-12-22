# postgres-spatial

PostgreSQL 18 with PostGIS, pgRouting and MobilityDB in one Docker image.
Intended public repository: `monad-wireless/postgres-spatial`.

The image extends a digest-pinned `pgrouting/pgrouting:18-3.6-4.0` base and
builds MobilityDB 1.3.0 from a checksum-verified release archive. The final
stage contains the extension and its runtime dependency, without the compiler.
The base PostgreSQL, PostGIS and pgRouting binaries are retained.

Supported platform: **linux/amd64**. Apple Silicon can build and run the tests
using Docker's emulation; a native arm64 release is not supplied.

The initial recipe was built and passed its integration tests on 2026-09-25
with PostgreSQL **18.3**, PostGIS **3.6.3**, pgRouting **4.0.1**, MobilityDB
**1.3.0**, GEOS **3.13.1** and PROJ **9.6.0**. These are the tested patch
versions; the release name below identifies their version lines.

## Build and verify

Requires Docker with Buildx and Python 3.10 or newer:

```sh
make check
```

This builds `postgres-spatial:test` and runs isolated integration tests. They
use random disposable volumes, no network and no published ports. The tests
cover fresh initialization, restarts, replacement of the original base image
on a retained PG18 volume, explicit/idempotent extension activation, persistent
temporal values, interpolation, tracking gaps, a GiST index and pgRouting.
They do not access an existing database or validate an application's workload.

Override the local tag with `make check IMAGE=postgres-spatial:development`.

## Run a new database

```sh
export POSTGRES_PASSWORD='replace-with-your-local-password'
docker compose up -d
docker compose exec postgres psql -U postgres -d spatial -c '\\dx'
```

The example publishes localhost port **55432** and creates its own volume.
On an empty volume, the image enables `postgis`, `pgrouting` and `mobilitydb`
in `POSTGRES_DB`. Standard PostgreSQL image environment variables, including
the supported `_FILE` password mechanism, remain available.

The image's default command preloads `postgis-3` and sets
`max_locks_per_transaction=128`, as recommended by MobilityDB. These settings
also apply to an existing data directory. If you override `command`, retain
both settings; merge any other required preloaded libraries into the list.
No `shared_buffers` override is imposed.

## Replace an existing PG18 image

This is a same-major image replacement, not a PostgreSQL major upgrade. Keep
the service name, credentials, database names and existing volume mapping.
PostgreSQL 18 uses `/var/lib/postgresql` as the volume mount in this base.
Before production replacement, restore a backup into an isolated volume and
verify the application's queries, other installed extensions and restore path.
All databases in the cluster share the restart.

Initialization scripts do **not** run on an existing volume. After replacing
the image, explicitly enable the extensions in each intended database. For
example, with this repository's Compose service and a database named `spatial`:

```sh
docker compose exec postgres psql -U postgres -d spatial \
  -f /usr/local/share/postgres-spatial/enable-extensions.sql
```

The script uses `CREATE EXTENSION IF NOT EXISTS`; it neither upgrades installed
extensions nor creates application tables. A cluster can therefore keep its
other databases free of MobilityDB objects.

Once temporal types are stored, rolling back to an image without MobilityDB
is not a complete rollback. Retain a compatible combined image or restore the
pre-change backup. Review MobilityDB release-specific upgrade instructions;
for example, its 1.3 release changed the binary format from 1.2.

## Releases

GitHub Container Registry package: `ghcr.io/monad-wireless/postgres-spatial`.
The initial release name is `18-3.6-4.0-1.3-r1`: PostgreSQL, PostGIS, pgRouting,
MobilityDB version lines, followed by this image's revision.

CI builds and tests pull requests and pushes to every branch. Successful branch
pushes and manual runs publish a branch tag, such as `:main`, `:master`, or
`:feature-spatial` for `feature/spatial`. Docker's metadata action sanitizes
branch names for use as image tags. Branch names that normalize to the same
tag share that alias; use the commit tag or digest to select an exact build.

Pushed release tags must match `ARG IMAGE_VERSION` in the Dockerfile and publish
that release tag. Every publication also includes `:sha-<full-commit-sha>`.
Pull requests and forks build/test without publishing. Only
`monad-wireless/postgres-spatial` can run the publication steps.

The image carries OCI source/revision labels to associate the GitHub Package
with this repository and commit, plus `org.opencontainers.image.ref.name`
with the original branch or tag name. CI uses `GITHUB_TOKEN` with
`packages: write`; no separate registry password is needed. The exact tested
image is tagged and pushed, without rebuilding after tests. CI retains a
package inventory artifact and does not publish a mutable `latest` tag.

Enable Actions package writes and make the GHCR package public after its
first publication if anonymous pulls are required. If a package already
exists, grant this repository Actions access to it. Use a published image
digest in deployments; branch tags move on subsequent successful builds.
For example, after the first successful push on `main`:

```sh
docker pull ghcr.io/monad-wireless/postgres-spatial:main
```

## Maintenance and provenance

The Dockerfile pins the base digest, MobilityDB source checksum and the GEOS,
PROJ, JSON-C and GSL development versions used for compilation. Runtime GEOS
and PROJ remain those of the base. Refresh these together and repeat
`make check`; do not allow an incidental package update to change spatial
libraries while adding an extension.

Build tools and package indexes are not fully snapshot-pinned, so this is not
a claim of bit-for-bit reproducibility. The build installs the PostgreSQL
development headers in the exact version of the base image's server, from the
PostgreSQL package archive when the live index no longer has it. Base and package
security updates require deliberate rebuilds and a new image revision.

The image includes the exact MobilityDB source archive and its license under
`/usr/share/doc/mobilitydb/`. See [THIRD_PARTY.md](THIRD_PARTY.md) for licensing.

Upstream documentation:

- [MobilityDB 1.3.0](https://github.com/MobilityDB/MobilityDB/releases/tag/v1.3.0)
- [MobilityDB installation requirements](https://github.com/MobilityDB/MobilityDB/blob/v1.3.0/README.md)
- [pgRouting Docker image](https://github.com/pgRouting/docker-pgrouting)
- [PostgreSQL image initialization and volume layout](https://hub.docker.com/_/postgres)
