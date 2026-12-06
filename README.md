\# Campus Wallet, Receipt Backup and Recovery

&#x20;

CSS4004 Distributed and Cloud Computing reference project.

&#x20;

This repository combines two assessments in one system:

&#x20;

\- \*\*Endterm pre-defense (40 points):\*\* file upload, S3 catalogue metadata, SHA-256 verification, backup, simulated original loss, and restore.

\- \*\*Final project (100 points):\*\* atomic campus-wallet transfers, double-entry ledger entries, deterministic JSON receipts, receipt backup, three YugabyteDB nodes, two backup workers, lease recovery, Raft failure experiments, and a full local Docker Compose deployment.

&#x20;

\## Architecture

&#x20;

FastAPI writes wallet and catalogue data to YugabyteDB YSQL. Ordinary uploads and generated wallet receipts are stored in MinIO, a self-hosted S3-compatible object store running on your own machine, under `originals/`. Backup workers copy objects to `backups/`, download them again, and compare SHA-256 hashes before marking jobs `VERIFIED`. Restore copies a verified backup to `restored/` and verifies the restored bytes.

&#x20;

A wallet transaction and its pending receipt metadata commit together in YugabyteDB. Receipt generation and S3 upload happen afterward in a worker. The receipt key and JSON content are deterministic, so retries do not create another financial transaction. Do not claim that YugabyteDB and S3 commit atomically.

&#x20;

\## Prerequisites

&#x20;

\- Python 3.12

\- Docker with Docker Compose

\- AWS CLI (used as an S3-compatible client for your local MinIO)

\- A local MinIO object store (one Docker container in the Compose file, no cloud account needed)

\- At least 8 GB free RAM for the final three-node local cluster

\- Git

&#x20;

\## Local endterm setup

&#x20;

1\. Copy `.env.example` to `.env`.

2\. Replace `RUN\_ID`, `ADMIN\_TOKEN`, `S3\_BUCKET`, and the MinIO credential placeholders. Never commit `.env`.

3\. Start MinIO and create the bucket using the commands in the lab tutorial (A1).

4\. Start one database node, the API, and one worker:

&#x20;

```bash

docker compose up -d yb1

until docker compose exec yb1 postgres/bin/pg\_isready -U yugabyte -h yb1; do sleep 2; done

docker compose up --build -d api backup-worker-1

docker compose ps

curl http://localhost:8000/health

```

&#x20;

The health response must contain your own `RUN\_ID`.

&#x20;

\## Final cluster setup

&#x20;

Set the multi-host connection string in `.env`:

&#x20;

```text

DATABASE\_URL=postgresql://yugabyte:yugabyte@yb1:5433,yb2:5433,yb3:5433/yugabyte?target\_session\_attrs=any

```

&#x20;

Then start the remaining database nodes and second worker:

&#x20;

```bash

docker compose --profile cluster up -d yb2 yb3

docker compose --profile cluster up -d --build api backup-worker-1 backup-worker-2

```

&#x20;

Check membership through `yb\_servers()`. Inspect Raft leadership in the YugabyteDB tablet UI. Leadership is per tablet; there is not one global database leader.

&#x20;

\## Main API routes

&#x20;

| Method | Route | Purpose |

|---|---|---|

| GET | `/health` | Check YugabyteDB, MinIO (S3), and `RUN\_ID` |

| POST | `/accounts` | Create a wallet account |

| GET | `/accounts` | List accounts for the current run |

| POST | `/transfers` | Make an idempotent atomic transfer |

| GET | `/transfers/{transfer\_id}` | Read a transfer and receipt metadata |

| GET | `/ledger/{transfer\_id}` | Read its DEBIT and CREDIT entries |

| POST | `/files` | Upload an ordinary file |

| GET | `/files` | List catalogue records for the current run |

| GET | `/files/{file\_id}` | Read file and backup-job status |

| GET | `/files/{file\_id}/download/{copy\_kind}` | Download `original`, `backup`, or `restored` |

| POST | `/files/{file\_id}/restore` | Restore from a verified backup |

&#x20;

Mutating routes require `X-Admin-Token`. Transfers also require a unique `Idempotency-Key` containing 3–100 characters.

&#x20;

\## Integration tests

&#x20;

Run tests only against your own environment and test `RUN\_ID`:

&#x20;

```bash

docker compose exec api pytest -q tests/test\_integration.py

```

&#x20;

For the short endterm defense, run only:

&#x20;

```bash

docker compose exec api pytest -q tests/test\_integration.py::test\_upload\_backup\_loss\_and\_restore

```

&#x20;

The recovery test deletes only the original object in MinIO. Never delete the backup during the loss exercise.

&#x20;

\## Load test

&#x20;

Set `SENDER\_ID` and `RECEIVER\_ID` to funded accounts with enough balance for every request. Use small transfers and unique idempotency keys:

&#x20;

```bash

export API\_URL=http://localhost:8000

export SENDER\_ID='your-sender-uuid'

export RECEIVER\_ID='your-receiver-uuid'

export REQUEST\_COUNT=50

export CONCURRENCY=5

docker compose exec -e API\_URL -e ADMIN\_TOKEN -e SENDER\_ID -e RECEIVER\_ID \\

\-e REQUEST\_COUNT -e CONCURRENCY \\

api python scripts/load\_transfers.py

```

&#x20;

Run load tests only against your own local deployment. Save raw output for the report.

&#x20;

\## Evidence and submission

&#x20;

Keep these directories in your repository:

&#x20;

\- `evidence/`: run manifest, raw test output, SQL results, checksum comparisons, deployment identifiers, and failure experiment records.

\- `report/`: concise endterm summary or final report.

\- `slides/`: five endterm slides or 10–12 final slides.

&#x20;

Every final screenshot and report must be traceable to the same `RUN\_ID` and Git commit. Do not invent successful writes during quorum loss or copy performance values from another run.

&#x20;

\## Deployment summary

&#x20;

Deploy the same Compose file from your final Git tag on your own machine with docker compose --profile cluster up -d --build and the settings from .env. The MinIO object store ships in the same Compose stack, so no extra services are needed; keep strong MinIO credentials in .env and never commit them. Everything stays local: the API listens on http://localhost:8000, MinIO on http://localhost:9000, and the database and workers communicate over the private Compose network.

&#x20;

Persistent Docker volumes are not backups. The three database containers on one host demonstrate container/process failure, not host-level high availability.

&#x20;

\## Security and integrity rules

&#x20;

\- Never commit credentials, tokens, private keys, or `.env`.

\- Do not expose ports 5433, 7000, 9000, or 15433 publicly.

\- Keep the stack local: do not forward or expose its ports beyond your own machine.

\- Recover the cluster fully between destructive experiments.

\- Record software versions and disclose AI assistance.

\- You must understand and be able to modify every part of the submitted code.

&#x20;

The source is syntax-checked reference code. Each student must run their own integration, recovery, failure, and deployment tests and submit actual results.



