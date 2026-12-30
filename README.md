# Fisheries database starter kit

**How many fish did two antennas detect?** Eight PIT tag reads become four site-level detections of distinct fish and just **three individual fish** across the two stations. Reproduce the count in PostgreSQL or base R, then trace each exception to a source row.

All records, dates, station names and tag codes are synthetic. This teaching example contains no field observations or customer data.

[Run the example](#run-the-example) · [Field dictionary](dictionary.md) · [Migration checklist](migration-checklist.md) · [Quality checks](checks.sql)

## Migrate a Microsoft Access fisheries database to PostgreSQL

Can you move a PIT tag database without changing the daily fish count? [Run the synthetic migration](migration/README.md) to follow nine exported rows through duplicate detection, fish identity matching and a four-row report comparison. The example deliberately tests a false zero and verifies that the failed import rolls back.

With Node.js 22 and Docker running, use `node migration/run.mjs` from the repository root. On Windows with PowerShell 7 and Access DAO, add `--access` to build and read a temporary Access database first.

![A fish links captures and lab samples to PIT tags. Raw antenna reads join to mapped tags and the coverage calendar to produce a daily report.](diagram.svg)

## Expected report

| UTC day | Bend | Ridge | What happened |
| --- | ---: | ---: | --- |
| May 3, 2026 | 2 | 2 | Both stations detected F01. Count that fish once across sites. |
| May 4, 2026 | 0 | Unavailable | Bend was monitored. Ridge had no verified coverage. |

Count each known fish once per station per UTC day with complete coverage. The blank in [expected.csv](expected.csv) becomes SQL `NULL` or R `NA`. Summing the site counts would double-count F01. These detections alone cannot establish direction of passage or population size.

## Run the example

Download or clone the repository, then open a terminal in the folder containing this README. Choose either route. Use only the included fictional records.

### Base R

With R and Rscript on your path, run the following command. No packages or database connection are required.

```sh
Rscript report.R
```

[report.R](report.R) prints the unmapped read, checks the four site-days against the reference and writes `reconciled.csv` on success. A mismatch stops the script. Use a fresh output folder if you need to retain earlier results.

### PostgreSQL

Use a local PostgreSQL server and a role that can create a disposable database. From the repository root, run these commands once with a new database name.

```sh
createdb fish_demo
psql -X -d fish_demo -f load.sql
psql -X -v ON_ERROR_STOP=1 -d fish_demo -f verify.sql
```

If you already have an empty test database, skip the first command and substitute its name. [load.sql](load.sql) creates the [schema](schema.sql), imports the CSV files and runs the review queries. It requires the psql client. [verify.sql](verify.sql) checks the original fixture, tests repeat reads and missing coverage in a transaction, then rolls back its test changes. The final result should say **Checks passed**.

To review a modified dataset, run `psql -X -d fish_demo -f checks.sql`. The last query lists any differences from the reference report.

## Follow the evidence

1. **Two tags, one fish.** Look up reads 1–3 in [reads.csv](reads.csv). T01 and T04 both map to F01 in [tags.csv](tags.csv). Inspect [fish.csv](fish.csv) to see the stable individual ID.
2. **Unknown tag.** Read 5 has code T99. Preserve the observation for review and exclude it from known-fish totals.
3. **Conflicting lab results.** Join [lab.csv](lab.csv) to [captures.csv](captures.csv). Samples S01 and S03 link to F01 but disagree on stock group. F03 has no result. Hold those stock assignments for review while counting eligible detections.
4. **Missing coverage.** Inspect [coverage.csv](coverage.csv) before interpreting an empty day. Supply a calendar row for every expected site-day.

## Try changing one rule

On a working copy, append `9,Ridge,2026-05-03T11:17:15Z,T03` to reads.csv. Rerun the R script. Nine reads should give the same daily totals. Then change the new tag to T02. The comparison should now fail because Ridge gains another fish. Restore the original file before running the database tests.

## Limits and next steps

The example assumes one permanent owner per tag code, timestamps ending in Z, and whole days of coverage. Production designs need explicit rules for reassigned codes, partial outages, late files, audit history and permissions. Keep real records and credentials out of public issues and examples.

[Review fish identity rules](https://arkcv.com/fisheries-data-systems/fish-identity) · [Test fisheries imports](https://arkcv.com/fisheries-data-systems/automated-quality-checks) · [Explore hydropower reporting](https://arkcv.com/hydropower-fisheries-database)

## License

Ark CV publishes this example, including its synthetic data, under the [MIT License](LICENSE).
