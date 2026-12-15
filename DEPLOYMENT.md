# Local deployment guide (PowerShell 5.1)

Use Docker Desktop in Linux-container mode, Git and AWS CLI v2 on a trusted Windows machine. The tested host had an i5-12500H and 15.73 GiB RAM. Make sufficient memory available for three database nodes.

## 1. Clean checkout and configuration

```powershell
git clone https://github.com/BainEsTaF/endterm.git campus-wallet-final-deploy
Set-Location .\campus-wallet-final-deploy
git checkout final-release
git rev-parse HEAD
Copy-Item .env.example .env
notepad .env
```

Choose a unique RUN_ID, lowercase bucket name and dedicated long random ADMIN_TOKEN / local MinIO credentials. The recorded run is CWFB-S23068095-RUN01 and bucket campus-wallet-s23068095-run01. Never upload .env.

Use the Final settings:

```dotenv
DATABASE_URL=postgresql://yugabyte:yugabyte@yb1:5433,yb2:5433,yb3:5433/yugabyte?target_session_attrs=any
S3_ENDPOINT_URL=http://localhost:9000
S3_ENDPOINT_URL_INTERNAL=http://minio:9000
LEASE_SECONDS=15
WORKER_DELAY_SECONDS=0
```

Import .env into the current PowerShell process. This loader supports simple NAME=value lines, comments, blanks and outer quotes, without shell expansion or inline comments.

```powershell
Get-Content -LiteralPath .env | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith('#')) {
        $pair = $line -split '=', 2
        if ($pair.Count -eq 2 -and $pair[0].Trim() -match '^[A-Za-z_][A-Za-z0-9_]*$') {
            $value = $pair[1].Trim().Trim('"').Trim("'")
            [Environment]::SetEnvironmentVariable($pair[0].Trim(), $value, 'Process')
        }
    }
}
$env:COMPOSE_PROJECT_NAME = 'campus-wallet-backup'
$env:AWS_DEFAULT_REGION = 'us-east-1'
$env:AWS_EC2_METADATA_DISABLED = 'true'
```

Keep the same Compose project name to reuse existing volumes. Another name creates separate volume names. Host tools use localhost; yb1 and minio are Docker DNS names. Reload shell values after .env edits, because shell values can override Compose interpolation.

## 2. MinIO and database nodes

```powershell
docker compose up -d minio yb1
docker compose exec -T yb1 postgres/bin/pg_isready -U yugabyte -h yb1 -p 5433
```

Repeat readiness checks while SQL starts. Up alone is not SQL readiness. Wait for MinIO before preparing a fresh bucket:

```powershell
aws s3api create-bucket --bucket "$env:S3_BUCKET" --endpoint-url http://localhost:9000
aws s3api put-bucket-versioning --bucket "$env:S3_BUCKET" --endpoint-url http://localhost:9000 --versioning-configuration Status=Enabled
aws s3api get-bucket-versioning --bucket "$env:S3_BUCKET" --endpoint-url http://localhost:9000
```

BucketAlreadyOwnedByYou means the bucket exists. Versioning adds a recovery mechanism; the demonstrated restore uses the distinct verified backup key. The current recreated bucket audit found no enabled versioning, so the report makes no claim that it was enabled during Final.

```powershell
docker compose --profile cluster up -d yb2 yb3
docker compose exec -T yb1 bin/ysqlsh -h yb1 -p 5433 -U yugabyte -d yugabyte -c "SELECT host,port,node_type,cloud,region,zone FROM yb_servers() ORDER BY host;"
docker compose exec -T yb1 bin/yugabyted status --base_dir=/home/yugabyte/yb_data
docker compose exec -T yb1 bin/yb-admin --master_addresses yb1:7100,yb2:7100,yb3:7100 get_universe_config
```

Wait for three nodes. Container names alone do not establish RF3. If the expanded lab still reports numReplicas:1, configure replication, wait for placement and inspect again:

```powershell
docker compose exec -T yb1 bin/yb-admin --master_addresses yb1:7100,yb2:7100,yb3:7100 modify_placement_info cloud1.datacenter1.rack1:3 3
```

This command matches the recorded single-zone placement and sets three replicas. It does not create three physical failure zones or move YB-Master processes. See the [yb-admin reference](https://docs.yugabyte.com/stable/admin/yb-admin/#modify_placement_info). The saved configuration records numReplicas:3. Inspect tablet placement/leadership in the UI at http://localhost:15433 before failure experiments. Membership SQL is not a tablet-leader view.

## 3. Start the complete application

```powershell
docker compose --profile cluster up -d --build api backup-worker-1 backup-worker-2
docker compose ps
Invoke-RestMethod http://localhost:8000/health
```

Expect seven services and the configured RUN_ID. Compose depends_on starts dependencies without waiting for SQL readiness. Startup can restart until dependencies are ready. Inspect failures instead of deleting volumes:

```powershell
docker compose logs --tail=80 api backup-worker-1 backup-worker-2 yb1
```

MinIO console: http://localhost:9001. Its credentials are AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY in local .env. The API uses HTTP unless a TLS proxy is configured.

## 4. Verification and persistence

Follow [docs/DEMO.md](docs/DEMO.md) for wallet, receipt and restore checks. For an intended new integration run, save the actual output:

```powershell
docker compose exec -T api pytest -q tests/test_integration.py 2>&1 | Tee-Object -FilePath evidence\raw\integration-tests.txt
```

Record its exit code. Tests create funded accounts, so compare balance totals only at equivalent checkpoints.

```powershell
docker compose --profile cluster down
docker compose --profile cluster up -d
Invoke-RestMethod http://localhost:8000/health
Invoke-RestMethod http://localhost:8000/accounts
```

Confirm known account IDs/balances and file UUIDs remain. Do not use down -v for this check: it deletes named volumes.

## Troubleshooting observed on this machine

### Unwritable new database volume

If logs show volume permission errors, repair the failing node directory. The pinned image uses UID 10001 and GID 100. Example for yb2:

```powershell
docker compose stop yb2
docker compose run --rm --no-deps --user "0:0" --entrypoint /bin/sh yb2 -c "chown -R 10001:100 /home/yugabyte/yb_data"
docker compose --profile cluster up -d yb2
```

This retains the volume contents.

### yb1 running but SQL refuses connections after restart

The recorded cluster retained only yb1:7100 in persisted current_masters while another node was master leader. Inspect logs/configuration first. For that exact condition, back up and update yb1's saved configuration:

```powershell
docker compose stop yb1
@'
import json, shutil
from pathlib import Path
p = Path('/home/yugabyte/yb_data/conf/yugabyted.conf')
backup = p.with_name('yugabyted.conf.before-master-fix')
if not backup.exists():
    shutil.copy2(p, backup)
cfg = json.loads(p.read_text())
cfg['current_masters'] = 'yb1:7100,yb2:7100,yb3:7100'
p.write_text(json.dumps(cfg, indent=2) + '\n')
print('current_masters updated')
'@ | docker compose run --rm --no-deps -T --entrypoint python3 yb1 -
docker compose up -d --no-deps --force-recreate yb1
docker compose exec -T yb1 postgres/bin/pg_isready -U yugabyte -h yb1 -p 5433
```

Use this only on an existing three-node cluster after diagnosis, not fresh bootstrap. Restore stopped DB nodes and wait for health before another experiment. A healthy yb2 SQL endpoint can provide read-only diagnostics while yb1 is unavailable.

## Security and recovery

Keep real .env and virtual environments outside Git. Compose publishes ports on all interfaces; secure or bind them before wider deployment. MinIO objects require credentials, while API reads lack per-user authorization. Volumes survive container replacement, not host loss. Independent object-store and SQL backups are needed for stronger disaster recovery.
