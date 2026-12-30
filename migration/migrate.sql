\set ON_ERROR_STOP on
-- Run from the repo root in an empty disposable database.
BEGIN;
\ir ../schema.sql
SET LOCAL TIME ZONE 'UTC';
CREATE TABLE handling_src (
  handlingid integer PRIMARY KEY CHECK (handlingid BETWEEN 1 AND 99),
  fishcode text NOT NULL, speciesname text NOT NULL, caughton date NOT NULL,
  station text NOT NULL, lengthcm numeric CHECK (lengthcm*10 = trunc(lengthcm*10)),
  tagcode text NOT NULL, samplecode text, stockcode text,
  CHECK ((samplecode IS NULL) = (stockcode IS NULL))
);
CREATE TABLE antenna_src (
  rowid integer PRIMARY KEY, eventid integer NOT NULL, station text NOT NULL,
  readtime timestamp NOT NULL, tagcode text NOT NULL
);
CREATE TABLE station_src (
  station text, surveyday date, completeday smallint NOT NULL CHECK (completeday IN (-1,0)),
  PRIMARY KEY(station,surveyday)
);
\copy handling_src FROM 'migration/exports/Handling.csv' WITH (FORMAT csv, HEADER true)
\copy antenna_src FROM 'migration/exports/Antenna.csv' WITH (FORMAT csv, HEADER true)
\copy station_src FROM 'migration/exports/StationDay.csv' WITH (FORMAT csv, HEADER true)
\copy expected FROM 'expected.csv' CSV HEADER

CREATE VIEW identity_map AS
 SELECT handlingid, fishcode, 'F'||fishcode AS fish_id,
        'C'||lpad(handlingid::text,2,'0') AS capture_id, tagcode
 FROM handling_src;
INSERT INTO fish SELECT DISTINCT fish_id,speciesname FROM handling_src JOIN identity_map USING(handlingid,fishcode,tagcode);
INSERT INTO tags SELECT DISTINCT tagcode,fish_id FROM identity_map;
INSERT INTO captures
 SELECT capture_id,fish_id,caughton,station,(lengthcm*10)::integer
 FROM handling_src JOIN identity_map USING(handlingid,fishcode,tagcode);
INSERT INTO lab
 SELECT samplecode,capture_id,stockcode
 FROM handling_src JOIN identity_map USING(handlingid,fishcode,tagcode) WHERE samplecode IS NOT NULL;
INSERT INTO coverage SELECT station,surveyday,completeday=-1 FROM station_src;
-- Collapse only matching payloads with the same event key. Conflicting
-- versions of one key fail the reads PK and abort the whole transaction.
INSERT INTO reads
 SELECT DISTINCT eventid,station,readtime AT TIME ZONE 'UTC',tagcode FROM antenna_src;

CREATE VIEW read_audit AS
 SELECT a.rowid,r.read_id,r.tag_id,r.fish_id,
   CASE WHEN a.rowid <> min(a.rowid) OVER (PARTITION BY a.eventid) THEN 'duplicate export'
        WHEN r.fish_id IS NULL THEN 'review tag' ELSE 'mapped' END AS disposition
 FROM antenna_src a JOIN review_reads r ON r.read_id=a.eventid;
CREATE VIEW lab_review AS
 SELECT f.fish_id, CASE WHEN count(l.sample_id)=0 THEN 'missing result'
                       ELSE 'conflicting results' END AS reason
 FROM fish f JOIN captures c USING(fish_id) LEFT JOIN lab l USING(capture_id)
 GROUP BY f.fish_id HAVING count(DISTINCT l.stock_group) <> 1;

\if :{?break_report}
  -- Negative control in the disposable test database only.
  UPDATE coverage SET available=true WHERE site='Ridge' AND day_utc='2026-05-04';
\endif
SELECT * FROM read_audit ORDER BY rowid;
SELECT * FROM lab_review ORDER BY fish_id;
SELECT site,day_utc,coalesce(d.fish_count::text,'Unavailable') AS migrated,
       coalesce(e.fish_count::text,'Unavailable') AS reference
 FROM daily d FULL JOIN expected e USING(site,day_utc) ORDER BY day_utc,site;
SELECT * FROM discrepancies;
DO $check$
BEGIN
 IF EXISTS (SELECT FROM discrepancies) OR (SELECT count(*) FROM daily) <> 4
 THEN RAISE EXCEPTION 'Daily report mismatch'; END IF;
 IF (SELECT count(*) FROM read_audit) <> 9 OR
    (SELECT array_agg(rowid ORDER BY rowid) FROM read_audit WHERE disposition <> 'mapped')
      IS DISTINCT FROM ARRAY[5,9] OR
    (SELECT count(DISTINCT fish_id) FROM review_reads) <> 3 OR
    (SELECT count(*) FROM lab_review) <> 2
 THEN RAISE EXCEPTION 'Unexpected audit results'; END IF;
END $check$;
\ir compare.sql
COMMIT;
