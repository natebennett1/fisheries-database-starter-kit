\set ON_ERROR_STOP on
BEGIN;
\ir schema.sql
\copy fish FROM 'fish.csv' WITH (FORMAT csv, HEADER true)
\copy tags FROM 'tags.csv' WITH (FORMAT csv, HEADER true)
\copy captures FROM 'captures.csv' WITH (FORMAT csv, HEADER true)
\copy lab FROM 'lab.csv' WITH (FORMAT csv, HEADER true)
\copy reads FROM 'reads.csv' WITH (FORMAT csv, HEADER true)
\copy coverage FROM 'coverage.csv' WITH (FORMAT csv, HEADER true)
\copy expected FROM 'expected.csv' WITH (FORMAT csv, HEADER true)
COMMIT;
\ir checks.sql
