# Evidence index

RUN_ID: CWFB-S23068095-RUN01. Validated code: 2942de7049d2fe06ee82cd3cab352a09cc42f05b.

Original screenshots remain byte-identical copies. screenshots_manifest.csv records hashes and sizes. Report/deck crops are layout excerpts, not replacements for originals. There are 15 Endterm and 37 Final images. The plaintext secret-configuration screenshot is excluded.

| Requirement | Evidence |
| --- | --- |
| Run, environment, Git | run_manifest.txt, raw/tested-code-commit.txt, raw/git-history.txt, raw/versions.txt |
| A1–A5 | screenshots/01 through 15 and separately named Endterm report/slides |
| B1 nodes/RF3 | screenshots/final/B1-01, raw/sql-membership.txt, raw/universe-config.json |
| B2 first transfer | B2-01 and B2-02 screenshots |
| B3 idempotency/race | B3-01 through B3-03 screenshots |
| B4 receipt/hashes | B4-01/02, s3/receipt-original.json and receipt-backup.json, raw/s3-hash-audit.txt |
| B5 lease recovery | B5-01: same job, worker-2 attempt 1, stop, worker-1 VERIFIED attempt 2. B5-00 is an earlier settings capture. |
| B6 failures | B6-01 through B6-08: node stops, actual ReadTimeout and recovery. Membership does not establish tablet leaders. |
| B7 tests/reconciliation | B7-01 historical screenshot (6 passed, 2 warnings, 6.02 s); final raw integration-tests.txt (6 passed, 2 warnings, 7.30 s, exit 0) and integration-run-context.txt. SQL results and query source are in raw/. |
| B8 deployment | B8-01 through B8-17; raw/compose-status.txt, health.json, s3-anonymous-access.txt |
| B8 deletion/restore | B8-09 through B8-12; s3/restored-smoke-sample.txt, raw/s3-hash-audit.txt |
| B9 load | raw/load-c1.txt, load-c5.txt, load-c10.txt, load-results.json, B9-01 |

Raw load files are original PowerShell UTF-16 text logs. Use Get-Content or a BOM-aware editor. Numeric summaries are also supplied as JSON. Read-only packaging captures have a timestamp in raw/capture-context.txt; they are not logs taken during the earlier failure experiment.

The first packaging audit total is 4380.00. The historical B7 total is 3320.00. The final integration rerun creates 1060.00 of initial test-account funding and ends at 5440.00. These are separate checkpoints, not a controlled conservation comparison. The final ledger audit again returns 0 rows. Current bucket versioning has no enabled status. Earlier Endterm versioning evidence describes the earlier setup; Final restore uses the distinct backup key.

Failure evidence is preserved as observed. The UI image shows under-replication. No per-tablet before/after leader-ID sequence or complete failure transcript is reconstructed from assumptions. The report makes the supported claims.
