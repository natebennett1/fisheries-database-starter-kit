-- Run after load.sql in the disposable example database.
BEGIN;
SET LOCAL search_path TO fish_example;
DO $test$
BEGIN
  IF (SELECT count(*) FROM reads) <> 8
     OR (SELECT count(*) FROM daily) <> 4
     OR (SELECT count(DISTINCT fish_id) FROM review_reads) <> 3
     OR EXISTS (SELECT FROM discrepancies)
     OR NOT EXISTS (SELECT FROM daily WHERE site='Bend' AND day_utc='2026-05-04' AND fish_count=0)
     OR NOT EXISTS (SELECT FROM daily WHERE site='Ridge' AND day_utc='2026-05-04' AND fish_count IS NULL)
  THEN RAISE EXCEPTION 'Unexpected reference report'; END IF;

  IF (SELECT array_agg(read_id ORDER BY read_id) FROM review_reads WHERE fish_id IS NULL)
       IS DISTINCT FROM ARRAY[5]
     OR (SELECT count(DISTINCT stock_group) FROM captures JOIN lab USING(capture_id) WHERE fish_id='F01') <> 2
     OR EXISTS (SELECT FROM captures JOIN lab USING(capture_id) WHERE fish_id='F03')
  THEN RAISE EXCEPTION 'Unexpected review exceptions'; END IF;

  INSERT INTO reads VALUES (9,'Ridge','2026-05-03T11:17:15Z','T03');
  IF EXISTS (SELECT FROM discrepancies) THEN RAISE EXCEPTION 'Repeat read increased the count'; END IF;
  UPDATE reads SET tag_id='T02' WHERE read_id=9;
  IF NOT EXISTS (SELECT FROM discrepancies WHERE site='Ridge' AND day_utc='2026-05-03' AND actual=3)
  THEN RAISE EXCEPTION 'Additional fish went undetected'; END IF;

  UPDATE coverage SET available=true WHERE site='Ridge' AND day_utc='2026-05-04';
  IF NOT EXISTS (SELECT FROM discrepancies WHERE site='Ridge' AND day_utc='2026-05-04' AND actual=0 AND expected_count IS NULL)
  THEN RAISE EXCEPTION 'Observed zero and missing coverage were conflated'; END IF;
END
$test$;
ROLLBACK;
SELECT 'Checks passed' AS result;
