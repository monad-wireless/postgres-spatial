\set ON_ERROR_STOP on
CREATE TABLE smoke_trajectory (id integer PRIMARY KEY, trip tgeompoint NOT NULL);
INSERT INTO smoke_trajectory VALUES
    (1, '[Point(0 0)@2026-01-01 00:00:00+00, Point(10 0)@2026-01-01 00:00:10+00]');
CREATE INDEX smoke_trajectory_gist ON smoke_trajectory USING gist (trip);

DO $$
DECLARE
    trajectory tgeompoint;
    gapped tgeompoint;
    route_cost float8;
BEGIN
    IF current_setting('server_version_num')::integer / 10000 <> 18 THEN
        RAISE EXCEPTION 'PostgreSQL major changed';
    END IF;
    IF (SELECT extversion FROM pg_extension WHERE extname='mobilitydb') IS DISTINCT FROM '1.3.0' THEN
        RAISE EXCEPTION 'Unexpected MobilityDB version';
    END IF;
    IF current_setting('max_locks_per_transaction')::integer < 128 THEN
        RAISE EXCEPTION 'MobilityDB lock setting missing';
    END IF;
    SELECT trip INTO STRICT trajectory FROM smoke_trajectory WHERE id=1;
    IF ST_Equals(valueAtTimestamp(trajectory, '2026-01-01 00:00:05+00'::timestamptz), ST_Point(5, 0)) IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'Time interpolation is incorrect';
    END IF;
    gapped := '{[Point(0 0)@2026-01-01 00:00:00+00, Point(1 0)@2026-01-01 00:00:01+00], [Point(9 0)@2026-01-01 00:00:09+00, Point(10 0)@2026-01-01 00:00:10+00]}'::tgeompoint;
    IF valueAtTimestamp(gapped, '2026-01-01 00:00:05+00'::timestamptz) IS NOT NULL THEN
        RAISE EXCEPTION 'A tracking gap was interpolated';
    END IF;
    SELECT max(agg_cost) INTO route_cost FROM pgr_dijkstra(
        'SELECT * FROM (VALUES (1::bigint,1::bigint,2::bigint,1.0::float8), (2,2,3,1.0)) AS e(id,source,target,cost)',
        1::bigint, 3::bigint, directed := true);
    IF route_cost IS DISTINCT FROM 2::float8 THEN
        RAISE EXCEPTION 'pgRouting failed: %', route_cost;
    END IF;
END $$;

SELECT version(), PostGIS_Full_Version(), pgr_version(), mobilitydb_version();
DROP TABLE smoke_trajectory;
