-- Independent normalized fixtures catch errors invisible in daily totals.
CREATE TEMP TABLE ref_fish (LIKE fish) ON COMMIT DROP;
\copy ref_fish FROM 'fish.csv' CSV HEADER
CREATE TEMP TABLE ref_tags (LIKE tags) ON COMMIT DROP;
\copy ref_tags FROM 'tags.csv' CSV HEADER
CREATE TEMP TABLE ref_captures (LIKE captures) ON COMMIT DROP;
\copy ref_captures FROM 'captures.csv' CSV HEADER
CREATE TEMP TABLE ref_lab (LIKE lab) ON COMMIT DROP;
\copy ref_lab FROM 'lab.csv' CSV HEADER
CREATE TEMP TABLE ref_reads (LIKE reads) ON COMMIT DROP;
\copy ref_reads FROM 'reads.csv' CSV HEADER
CREATE TEMP TABLE ref_coverage (LIKE coverage) ON COMMIT DROP;
\copy ref_coverage FROM 'coverage.csv' CSV HEADER
DO $check$
DECLARE t text; differs boolean;
BEGIN
 FOREACH t IN ARRAY ARRAY['fish','tags','captures','lab','reads','coverage'] LOOP
   EXECUTE format('SELECT EXISTS (
     (TABLE %1$I EXCEPT ALL TABLE %2$I) UNION ALL
     (TABLE %2$I EXCEPT ALL TABLE %1$I))', t, 'ref_'||t) INTO differs;
   IF differs THEN RAISE EXCEPTION 'Row mismatch in %', t; END IF;
 END LOOP;
END $check$;
