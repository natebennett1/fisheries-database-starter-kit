SET search_path TO fish_example;
-- Unknown tag or absent coverage. Expected read 5.
SELECT r.* FROM review_reads r LEFT JOIN coverage c USING(site,day_utc)
 WHERE fish_id IS NULL OR c.available IS NOT TRUE;
-- Conflicting stock assignments. Expected F01. Hold group reporting pending review.
SELECT fish_id FROM captures JOIN lab USING(capture_id) GROUP BY fish_id HAVING count(DISTINCT stock_group)>1;
-- Missing lab result. Expected F03.
SELECT fish_id FROM fish EXCEPT SELECT fish_id FROM captures JOIN lab USING(capture_id);
SELECT * FROM daily ORDER BY day_utc,site;
-- Must return no rows before sign-off.
SELECT * FROM discrepancies;
