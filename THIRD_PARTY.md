# Third-party software

The MIT license in this repository covers the image recipe, tests and docs.
It does not relicense software contained in the image.

- PostgreSQL: PostgreSQL License, https://www.postgresql.org/about/licence/
- PostGIS: GPL-2.0-or-later, https://github.com/postgis/postgis
- pgRouting: GPL-2.0-or-later, https://github.com/pgRouting/pgrouting
- MobilityDB 1.3.0: PostgreSQL License, https://github.com/MobilityDB/MobilityDB/tree/v1.3.0
- Debian packages retain their individual licenses and copyright notices in
  `/usr/share/doc/`. The base is the pinned upstream pgRouting image.

MobilityDB's license and checksum-verified source archive are included at
`/usr/share/doc/mobilitydb/`. Its vendored components carry their own notices
in that source archive. The runtime also includes libraries such as GEOS,
PROJ and GSL under their upstream licenses. Package inventories are retained
by the build workflow. Preserve the upstream distribution notices and source
availability obligations when redistributing images.
