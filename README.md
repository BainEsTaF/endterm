# Campus Wallet Final Project

Local wallet transfers, deterministic receipts and verified file backup/recovery.
Mikhalskiy Ivan, S23068095. RUN_ID: `CWFB-S23068095-RUN01`.

The final stack runs FastAPI, three YugabyteDB nodes, MinIO and two background workers on one Docker host. It retains the Endterm upload/catalogue/backup/loss/restore workflow.

## Start and demonstrate

Follow [DEPLOYMENT.md](DEPLOYMENT.md) for a clean checkout, credentials, initial bucket/cluster setup and readiness checks. Use [docs/DEMO.md](docs/DEMO.md) for the 10-minute PowerShell demonstration. Commands target Windows PowerShell 5.1. Use `curl.exe` for multipart uploads; bare `curl` is an alias for Invoke-WebRequest in that shell.

Once `.env`, the bucket and cluster have been prepared:

```powershell
$env:COMPOSE_PROJECT_NAME = 'campus-wallet-backup'
docker compose --profile cluster up -d --build
Invoke-RestMethod http://localhost:8000/health
docker compose ps
```

Compose reads `.env` for interpolation. Host-side PowerShell and AWS CLI also need the environment loaded as shown in the deployment guide. Shell variables can override `.env`; reload them after edits.

## Implementation

| File | Responsibility |
| --- | --- |
| `app/main.py` | Account/transfer API, ordered account locks, ledger writes, uploads and verified restore |
| `app/worker.py` | Deterministic receipts, leased job claims, checksum backup and ownership-checked completion |
| `app/schema.sql` | Accounts, transfers, double-entry ledger, file catalogue and backup jobs |
| `app/storage.py` | MinIO reads, writes, copies and SHA-256 on upload |
| `app/db.py`, `app/config.py` | SQL connection and environment settings |
| `scripts/simulate_loss.py` | Delete the explicitly supplied original key during the recovery exercise |
| `scripts/load_transfers.py` | 1.00 transfers with unique keys, throughput and latency summary |
| `tests/test_integration.py` | Six integration tests |

A new transfer locks both accounts in UUID order, checks balance, changes both balances and inserts a transfer, one DEBIT, one CREDIT and a pending receipt row in one SQL transaction. A repeated `(run_id, idempotency_key)` returns the existing transfer with HTTP 200. A new transfer returns HTTP 201.

The worker serializes receipts with sorted JSON keys and fixed indentation. It verifies the original hash against the catalogue, copies the object, downloads the backup and verifies its hash before recording `BACKED_UP` / `VERIFIED`. Restore checks the backup and restored bytes against the catalogue hash.

| Object | S3 key |
| --- | --- |
| Uploaded original | `originals/<RUN_ID>/<file_id>/<name>` |
| Receipt original | `originals/<RUN_ID>/receipts/<transfer_id>.json` |
| Backup | `backups/<RUN_ID>/<file_id>/<name>` |
| Restored copy | `restored/<RUN_ID>/<file_id>/<name>` |

## Recorded results

Validated application code: `2942de7049d2fe06ee82cd3cab352a09cc42f05b`.
The final packaging commit adds documentation and evidence without changing the tested application. Resolve the submitted release with `git rev-parse 'final-release^{}'`.

- Final validation: **6 passed, 2 warnings in 7.30 s**, exit code 0. Raw output and timestamps are in evidence/raw. The earlier B7 screenshot records 6.02 s. Warnings concern botocore's deprecated `datetime.utcnow()` call.
- Two concurrent 80.00 requests against 100.00: one HTTP 201, one HTTP 409, sender balance 20.00, exactly one transfer.
- Lease recovery: `RUNNING / worker-2 / attempts=1` becomes `VERIFIED / worker-1 / attempts=2` after stopping worker-2.
- Deployed smoke test: receipt verified, original deletion 404, restore hashes and bytes matched.
- Redeploy without deleting volumes preserved accounts and catalogue entries.

| Clients | Requests | Seconds | Requests/s | Median ms | P95 ms | Errors |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 50 | 22.77 | 2.20 | 434.28 | 513.59 | 0 |
| 5 | 50 | 7.53 | 6.64 | 700.78 | 860.33 | 0 |
| 10 | 50 | 5.42 | 9.23 | 953.34 | 1565.83 | 0 |

Timings measure transfer HTTP responses, not completion of every asynchronous receipt backup. The B6 failure workload is separate from the B9 benchmark.

## Submission materials

- [Editable report](report/Campus_Wallet_Final_Report_Mikhalskiy_Ivan.docx) and [PDF](report/Campus_Wallet_Final_Report_Mikhalskiy_Ivan.pdf).
- [12-slide PDF](report/slides/Campus_Wallet_Final_Presentation.pdf), [editable Canva link](report/slides/CANVA.md) and self-contained HTML source.
- [Evidence index](evidence/README.md), [manifest](evidence/run_manifest.txt), raw outputs and original screenshots.
- [Deployment guide](DEPLOYMENT.md), [live demo](docs/DEMO.md) and [viva notes](docs/VIVA.md).
- Earlier Endterm files remain separately named. `endterm` and `endterm-pre-defense` preserve that checkpoint; `final-release` identifies the final package.

## Tests

These commands create their own test accounts/files. Run against this project's local test data:

```powershell
# Endterm A5 selected file test
docker compose exec api pytest -q tests/test_integration.py::test_upload_backup_loss_and_restore
# Final B7 all six tests
docker compose exec -T api pytest -q tests/test_integration.py
```

## Limitations

All replicas share one host. MinIO originals/backups share one volume; there is no independent catalogue backup. SQL and S3 have separate commit boundaries. Leases have no heartbeat or fencing token. Ownership checks protect SQL completion rather than every S3 write. Reusing a key with a changed body returns the earlier transfer. Startup/failover can expose dependency errors and timeouts. The system uses HTTP, a static write token, reads without per-user authorization and 5 MiB in-memory uploads. The supplied Compose publishes host ports on all interfaces; use a trusted machine/network.

## Sources and contribution

Reference: *Campus Wallet, Receipt Backup and Recovery — Full Lab Tutorial*, §§1–2, Parts A–C and B9/D1. The core implementation follows the supplied source. Individual work includes configuration, PowerShell commands, experiments, evidence collection, the replay status fix and database startup troubleshooting.

Raft: [YugabyteDB, Replication in DocDB](https://docs.yugabyte.com/stable/architecture/docdb-replication/replication/). A tablet has its own leader. `yb_servers()` shows membership, not leadership.
Environment: [Docker, variable precedence](https://docs.docker.com/compose/how-tos/environment-variables/envvars-precedence/).

Codex помогал конвертировать команды для powershell и исправления Errors во время выполнения.
