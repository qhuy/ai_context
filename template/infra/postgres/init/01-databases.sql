-- Executed once by the postgres image on an empty data volume
-- (core/starter-engine). The application database comes from POSTGRES_DB;
-- integration tests use their own database, isolated and disposable.
CREATE DATABASE app_test;
