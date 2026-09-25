# postgres-spatial

Standalone public image repository, intended for `monad-wireless/postgres-spatial`.
It has no dependency on the enclosing research checkout or its credentials.

- Git is read-only to coding agents. Do not initialize, commit, push or publish.
- Keep PostgreSQL 18, PostGIS, pgRouting and MobilityDB together. Pin the base
  image digest and MobilityDB archive checksum; version changes are deliberate.
- `make check` is the gate: build and test fresh initialization, retained PG18
  volume activation, restarts, temporal semantics and routing in local Docker.
- Tests create only uniquely named, network-isolated containers and volumes.
  Never attach a production volume or use global Docker prune commands.
- Linux amd64 is the supported platform. Do not advertise arm64 until a pinned
  base and the same integration checks exist for it.
- No deployment or database migration runs from CI. Branch pushes, tagged
  releases and manual runs in the upstream repository publish the exact image
  that passed tests to GHCR. Pull requests and forks never publish.
- An existing database needs explicit extension activation. Never silently
  modify or upgrade existing extension schemas during container startup.
