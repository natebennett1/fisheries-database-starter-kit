# Field dictionary
The first field of each entity is its unique key. Codes are fictional text unless noted.
- fish: fish_id is the stable animal ID. species is the field species label.
- tags: tag_id is a unique PIT code. fish_id links to fish. Multiple codes may identify one fish.
- captures: capture_id identifies a handling event. fish_id links to fish. day_utc is its UTC date,
  site is a station alias, length_mm is positive whole millimeters if measured.
- lab: sample_id identifies a specimen. capture_id links to captures. stock_group is an illustrative
  genetic assignment (A or B). Missing samples have no row.
- reads: read_id is a unique integer event key. site identifies an antenna station.
  observed_utc is an ISO UTC timestamp. tag_id is the raw code, possibly unknown.
- coverage: site + day_utc form the key. available is true for a verified complete day,
  false for unavailable coverage. Partial days require a finer interval model.
- expected / daily: same site and UTC date key. fish_count is the nonnegative count
  of distinct mapped fish, blank when unavailable. expected is the independent fixture.
  daily is calculated. discrepancies compares both, including missing rows.
