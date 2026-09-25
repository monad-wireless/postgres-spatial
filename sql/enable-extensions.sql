\set ON_ERROR_STOP on
-- Explicitly run this in each existing database that needs these extensions.
-- Never update existing extension versions implicitly during image startup.
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgrouting;
CREATE EXTENSION IF NOT EXISTS mobilitydb;
