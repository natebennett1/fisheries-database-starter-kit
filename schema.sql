CREATE SCHEMA fish_example;
SET search_path TO fish_example;
CREATE TABLE fish(fish_id text PRIMARY KEY, species text NOT NULL);
CREATE TABLE tags(tag_id text PRIMARY KEY, fish_id text NOT NULL REFERENCES fish);
CREATE TABLE captures(capture_id text PRIMARY KEY, fish_id text NOT NULL REFERENCES fish,
 day_utc date NOT NULL, site text NOT NULL, length_mm integer CHECK(length_mm>0));
CREATE TABLE lab(sample_id text PRIMARY KEY, capture_id text NOT NULL REFERENCES captures, stock_group text NOT NULL);
CREATE TABLE coverage(site text, day_utc date, available boolean NOT NULL, PRIMARY KEY(site,day_utc));
-- Preserve unmapped tag codes at intake.
CREATE TABLE reads(read_id integer PRIMARY KEY, site text NOT NULL, observed_utc timestamptz NOT NULL, tag_id text NOT NULL);
CREATE TABLE expected(site text, day_utc date, fish_count integer, PRIMARY KEY(site,day_utc));
CREATE VIEW review_reads AS
 SELECT r.*, t.fish_id, (r.observed_utc AT TIME ZONE 'UTC')::date AS day_utc FROM reads r LEFT JOIN tags t USING(tag_id);
CREATE VIEW daily AS
 SELECT c.site,c.day_utc,CASE WHEN c.available THEN count(DISTINCT r.fish_id) END AS fish_count
 FROM coverage c LEFT JOIN review_reads r USING(site,day_utc) GROUP BY c.site,c.day_utc,c.available;
CREATE VIEW discrepancies AS
 SELECT site,day_utc,d.fish_count actual,e.fish_count expected_count FROM daily d FULL JOIN expected e USING(site,day_utc)
 WHERE d.site IS NULL OR e.site IS NULL OR d.fish_count IS DISTINCT FROM e.fish_count;
