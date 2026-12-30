# Migrate a synthetic PIT tag database from Microsoft Access to PostgreSQL

**Did the migration change the daily fish count?** Check the output against a frozen [station report](../expected.csv), then compare every migrated row with six independently stored tables. A report can agree even when a length, species or lab result was copied incorrectly.

All identifiers and observations are invented. This is a teaching exercise for one small database. It accepts no database path, customer file or connection string.

## Run it

Start Docker with Linux containers and install Node.js 22. From the [repository root](../README.md), choose one command. The first run may download the official PostgreSQL 16 Alpine image. No npm install is needed.

| Route | Command | What it exercises |
| --- | --- | --- |
| Portable | `node migration/run.mjs` | Starts at the three synthetic CSV exports. Works without Access. |
| Full Access round trip | `node migration/run.mjs --access` | Requires Windows, PowerShell 7 (`pwsh`) and a matching Microsoft Access Database Engine with DAO.DBEngine.120. Builds a temporary .accdb, closes it, reopens it read-only and exports the typed fields. |

The Access route checks the exported contents against the seeds after normalizing line endings and trailing whitespace. Only the CSVs and named SQL files enter the container. Both routes create a fresh database with no host mount, network connection or published port. The runner removes its container and temporary files on exit. Run the command again to start fresh.

## What should appear

| UTC date | Station | Reference | PostgreSQL | Reason |
| --- | --- | ---: | ---: | --- |
| May 3, 2026 | Bend | 2 | 2 | F01 and F02. Hold tag T99 for review. |
| May 3, 2026 | Ridge | 2 | 2 | F01 and F03. Repeated reads count once per fish. |
| May 4, 2026 | Bend | 0 | 0 | Verified coverage with no detections. |
| May 4, 2026 | Ridge | Unavailable | Unavailable | Coverage missing. Keep the count null. |

The final lines include **Checks passed** and **All six tables match. Four site-days reconciled. Three distinct fish.** A failed assertion exits with a nonzero status.

## Map the Access fields

| Source and grain | Conversion | PostgreSQL destination |
| --- | --- | --- |
| [Handling](exports/Handling.csv), one row per capture | Preserve FishCode as text. Prefix 01 with F. Format HandlingID 1 as C01. Convert LengthCM to whole millimeters. | fish, captures, identity_map |
| Handling.TagCode | Keep each tag linked to one fish. T01 and T04 both identify F01. | tags |
| Handling.SampleCode and StockCode | Preserve the capture link. A blank pair means no sample. Reject a half-filled pair. | lab |
| [Antenna](exports/Antenna.csv), one row per export entry | Keep RowID for audit. Use EventID as the event key. Interpret the zone-free Access Date/Time as UTC by fixture convention. | antenna_src, reads, read_audit |
| [StationDay](exports/StationDay.csv), one row per scheduled day and station | Convert Access Yes (-1) and No (0) to Boolean. Reject other codes. | coverage |

## Trace the exceptions

1. **Repeat versus duplicate.** Rows 7 and 8 are separate reads a minute apart. Row 9 repeats event 8 exactly. Keep all nine source rows and load eight events. Different payloads for one EventID violate the primary key and abort the transaction.
2. **Unknown tag.** Event 5 survives in reads. Seven mapped events identify three fish. F01 appears at both stations, so adding the two station counts overstates the number of fish.
3. **Lab review.** F01 has conflicting assignments and F03 has no result. The lab_review view flags both. Neither issue changes the known-fish count. No stock assignment is inferred.
4. **False zero.** The runner first flips Ridge coverage on May 4. The report check rejects the changed result and the runner verifies that the schema rolled back. It then runs the clean migration and [existing regression tests](../verify.sql).

## Inspect the database yourself

For a persistent teaching copy, use PostgreSQL 16 and psql in a **new disposable database**. Run from the repository root. These commands use the CSV route and retain the migrated data.

```sh
createdb fish_migration_demo
psql -X -d fish_migration_demo -f migration/migrate.sql
psql -X -d fish_migration_demo -c "TABLE fish_example.identity_map"
psql -X -d fish_migration_demo -c "SELECT * FROM fish_example.read_audit ORDER BY rowid"
psql -X -d fish_migration_demo -c "TABLE fish_example.discrepancies"
```

[Migration SQL](migrate.sql) creates the [shared schema](../schema.sql) once. An existing schema stops the import. [Row checks](compare.sql) compare both directions, including duplicate multiplicity. The reference CSVs are checks only. No target rows are populated from the six reference tables.

## Boundaries

This fixture assumes fixed columns, simple text without commas or quotes, two-digit fish codes, one tag owner, UTC timestamps and whole-day coverage. It demonstrates a fresh snapshot import. Incremental updates, Access forms, macros, linked tables, changing tag ownership and local time rules require separate work. See the [pilot checklist](../migration-checklist.md) before planning a cutover.
