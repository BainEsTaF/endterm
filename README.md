# Campus Wallet: Endterm file backup and recovery

CSS4004 Distributed and Cloud Computing. Student: Mikhalskiy Ivan, S23068095.

This checkpoint accepts a file through FastAPI, stores the original in local MinIO, records its SHA-256 in a YugabyteDB catalogue, and creates a verified background backup. Recovery copies that backup to a separate `restored/` key and checks the recovered bytes again.

The Endterm stack has four services: `minio`, `yb1`, `api`, and `backup-worker-1`. The reference source also contains later Wallet functionality. Endterm uses one database node and one worker; the `cluster` profile belongs to the later assessment.

## Prerequisites

- Docker Desktop running Linux containers, with Docker Compose.
- Git, AWS CLI and `curl.exe` available in PowerShell.
- Internet access for the initial image pulls and Python package build. The running lab uses local services and does not require an AWS account.

```powershell
docker --version
docker compose version
git --version
aws --version
curl.exe --version
```

Run the following commands from the repository root in **one PowerShell window**. Each single-line command is complete. Bash commands such as `source`, `export`, `printf`, `sha256sum` and `cmp` are replaced below with Windows commands.

## A1. Configure the local environment and MinIO

Create the local configuration only if it does not already exist:

```powershell
if (-not (Test-Path .\.env)) { Copy-Item .\.env.example .\.env }
notepad .\.env
```

Set these fields in `.env` as plain `KEY=value` lines without quotes:

| Field | Value or purpose |
|---|---|
| `RUN_ID` | Use your unique run, for example `CWFB-S23068095-RUN01` for this student's recorded session |
| `S3_BUCKET` | Lowercase name, for example `campus-wallet-s23068095-run01` |
| `ADMIN_TOKEN` | A long, locally generated API secret |
| `AWS_ACCESS_KEY_ID` | Your chosen local MinIO username |
| `AWS_SECRET_ACCESS_KEY` | A different long, locally generated MinIO password |
| `DATABASE_URL` | `postgresql://yugabyte:yugabyte@yb1:5433/yugabyte` |
| `S3_ENDPOINT_URL` | `http://localhost:9000` for the host CLI |
| `S3_ENDPOINT_URL_INTERNAL` | `http://minio:9000` for the containers |

Generate separate random values for the two secret fields locally. Keep real values in `.env`; `.env.example` remains a template. The loader below handles the simple unquoted format used by the lab:

```powershell
Get-Content .\.env | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith("#")) {
        if (-not $line.Contains("=")) { throw "Invalid .env line" }
        $name, $value = $line -split "=", 2
        [Environment]::SetEnvironmentVariable($name.Trim(), $value.Trim(), "Process")
    }
}
$api = "http://localhost:8000"
$s3Endpoint = "http://localhost:9000"
$bucket = $env:S3_BUCKET
$runId = $env:RUN_ID
git check-ignore .env
git ls-files -- .env
```

The first Git check prints `.env`; the second prints nothing. Keep credentials out of screenshots and committed logs.

```powershell
docker compose up -d minio
docker compose ps minio
```

Open the [MinIO console](http://localhost:9001). Sign in using the two MinIO values in `.env`. After MinIO is ready, create the bucket once:

```powershell
aws s3api create-bucket --bucket "$bucket" --endpoint-url "$s3Endpoint"
aws s3 ls --endpoint-url "$s3Endpoint"
```

If the bucket already exists, reuse it. Optional versioning, enabled in the recorded run:

```powershell
aws s3api put-bucket-versioning --bucket "$bucket" --endpoint-url "$s3Endpoint" --versioning-configuration Status=Enabled
aws s3api get-bucket-versioning --bucket "$bucket" --endpoint-url "$s3Endpoint"
```

## A2. Start one database node, the API and one worker

The pinned YugabyteDB image runs as UID `10001`, GID `100`. A newly created named volume can initially belong to root, which caused `Permission denied: /home/yugabyte/yb_data/conf` in this run. Prepare the volume ownership once. This changes ownership of the database directory and preserves its contents:

```powershell
docker compose stop yb1
docker compose run --rm --no-deps --user "0:0" --entrypoint /bin/sh yb1 -c "chown -R 10001:100 /home/yugabyte/yb_data"
docker compose up -d yb1
```

Wait for YSQL on port `5433`, with a bounded startup wait:

```powershell
$deadline = (Get-Date).AddSeconds(180)
do {
    docker compose exec -T yb1 postgres/bin/pg_isready -U yugabyte -h yb1 -p 5433
    $dbReady = ($LASTEXITCODE -eq 0)
    if (-not $dbReady) {
        if ((Get-Date) -ge $deadline) { throw "Database not ready; inspect docker compose logs yb1" }
        Start-Sleep -Seconds 2
    }
} until ($dbReady)
docker compose up --build -d api backup-worker-1
docker compose ps
```

Once the API starts, this must return `status=ok` and your RUN_ID:

```powershell
Invoke-RestMethod "$api/health" | ConvertTo-Json
```

If startup fails, inspect `docker compose logs --tail=80 yb1 api backup-worker-1`. The regular database container continues to run as its default non-root user after the ownership preparation.

## A3. Upload and verify a backup

Create and upload a small sample, then capture its generated UUID automatically:

```powershell
Set-Content -Path .\sample.txt -Value "Campus recovery evidence for $runId" -Encoding UTF8
$uploadJson = curl.exe --silent --show-error --fail -X POST "$api/files?owner_name=student-a" -H "X-Admin-Token: $env:ADMIN_TOKEN" -F "file=@sample.txt"
if ($LASTEXITCODE -ne 0) { throw "Upload failed" }
$upload = $uploadJson | ConvertFrom-Json
$fileId = $upload.file_id
$upload | ConvertTo-Json
```

The worker automatically picks up the queued job. Wait for both successful states:

```powershell
$deadline = (Get-Date).AddSeconds(60)
do {
    $catalogue = Invoke-RestMethod "$api/files/$fileId"
    $verified = ($catalogue.file.status -eq "BACKED_UP" -and $catalogue.backup_job.status -eq "VERIFIED")
    if ($catalogue.backup_job.status -eq "FAILED") { throw $catalogue.backup_job.last_error }
    if (-not $verified) {
        if ((Get-Date) -ge $deadline) { throw "Backup did not verify; inspect worker logs" }
        Start-Sleep -Seconds 2
    }
} until ($verified)
$catalogue | ConvertTo-Json -Depth 5
docker compose logs --tail=50 backup-worker-1
```

Independently list the objects, download the backup and compare checksums:

```powershell
aws s3 ls "s3://$bucket/originals/$runId/$fileId/" --recursive --endpoint-url "$s3Endpoint"
aws s3 ls "s3://$bucket/backups/$runId/$fileId/" --recursive --endpoint-url "$s3Endpoint"
aws s3 cp "s3://$bucket/backups/$runId/$fileId/sample.txt" .\backup-copy.txt --endpoint-url "$s3Endpoint"
if ($LASTEXITCODE -ne 0) { throw "Backup download failed" }
$sampleHash = (Get-FileHash .\sample.txt -Algorithm SHA256).Hash.ToLowerInvariant()
$backupHash = (Get-FileHash .\backup-copy.txt -Algorithm SHA256).Hash.ToLowerInvariant()
if ($sampleHash -ne $upload.sha256 -or $backupHash -ne $sampleHash) { throw "Backup checksum mismatch" }
Get-FileHash .\sample.txt, .\backup-copy.txt -Algorithm SHA256 | Format-List Path, Hash
```

Original key: `originals/RUN_ID/file_id/sample.txt`. Backup key: `backups/RUN_ID/file_id/sample.txt`. The catalogue stores metadata and copy keys; MinIO stores the bytes.

## A4. Simulate original loss and restore

Select the exact original key for this upload and validate it before deletion:

```powershell
$originalKey = aws s3api list-objects-v2 --bucket "$bucket" --endpoint-url "$s3Endpoint" --prefix "originals/$runId/$fileId/" --query "Contents[0].Key" --output text
if ($LASTEXITCODE -ne 0 -or $originalKey -cne "originals/$runId/$fileId/sample.txt") { throw "Unexpected original key; deletion stopped" }
$originalKey
docker compose exec -T api python scripts/simulate_loss.py "$originalKey"
aws s3api head-object --bucket "$bucket" --key "$originalKey" --endpoint-url "$s3Endpoint"
```

The final command must return **404 Not Found**. A connection error or 403 does not prove original loss. With versioning enabled, a normal delete creates a delete marker, so historical versions may remain. This application restores from `backups/`, not by rolling back an object version.

After confirming 404, restore and download the recovered copy:

```powershell
$restore = Invoke-RestMethod -Method Post -Uri "$api/files/$fileId/restore" -Headers @{ "X-Admin-Token" = $env:ADMIN_TOKEN }
$restore | ConvertTo-Json
curl.exe --silent --show-error --fail -L "$api/files/$fileId/download/restored" -o .\restored-copy.txt
if ($LASTEXITCODE -ne 0) { throw "Restored file download failed" }
$restoredHash = (Get-FileHash .\restored-copy.txt -Algorithm SHA256).Hash.ToLowerInvariant()
if ($restoredHash -ne $sampleHash) { throw "Restored checksum mismatch" }
Get-FileHash .\sample.txt, .\restored-copy.txt -Algorithm SHA256 | Format-List Path, Hash
fc.exe /b .\sample.txt .\restored-copy.txt
if ($LASTEXITCODE -eq 0) { "RESTORE TEST PASSED" } else { throw "Byte comparison failed" }
```

The response must show `RESTORED`. Recovery creates `restored/RUN_ID/file_id/sample.txt`; the original key remains unavailable and the verified backup remains intact.

## A5. Run the Endterm integration test

```powershell
New-Item -ItemType Directory -Path .\evidence\tests -Force | Out-Null
docker compose exec -T api pytest -q tests/test_integration.py::test_upload_backup_loss_and_restore 2>&1 | Tee-Object -FilePath .\evidence\tests\latest-local-pytest.txt
if ($LASTEXITCODE -ne 0) { throw "Endterm integration test failed" }
```

This test creates a separate fresh file, waits for backup, deletes only that file's original, restores and asserts byte equality and SHA-256 equality. The recorded manual run passed with two botocore deprecation warnings in 1.72 seconds. A separately captured packaging rerun and its actual duration are saved under `evidence/tests/`; test duration is not a performance benchmark.

## Evidence and reproducibility

See [the evidence index](evidence/README.md), [run manifest](evidence/run_manifest.json) and [screenshot manifest](evidence/screenshots_manifest.csv). The selected captures cover tool versions, ignored credentials, MinIO versioning, database readiness, health, upload, VERIFIED backup, original loss and 404, restored bytes, and the integration result. Original screenshots are copied without pixel edits. Local sample, backup and restored files are preserved under `evidence/files/` with their SHA-256 checksums.

Additional validation recorded during the assisted recheck returned 401 for an invalid admin token, 422 for an empty file, 413 for a file above 5 MiB, and 403 for anonymous MinIO backup access. Runtime logs contain no actual secret values. The screenshot of the open `.env` file is excluded.

The `.env` file and working copies of sample/downloaded files in the repository root are ignored. Git attributes preserve exact bytes in screenshots, evidence samples and the captured raw pytest log across checkouts. Report and presentation files are intentionally kept outside this checkpoint for now at the owner's request. The local tags `endterm` and `endterm-pre-defense` identify the packaged code and evidence revision. GitHub publishing is configured separately when the repository URL is supplied.

## Limitations and attribution

All copies share one host and one MinIO bucket, so disk or host loss can affect every copy. The single database node and catalogue have no independent backup. Uploads are limited to 5 MiB and are read into memory. A static admin token protects mutating routes; catalogue and download routes do not implement per-user authentication. Keep the lab on a trusted local machine. The saved test covers the file recovery path, not the later distributed or Wallet scenarios.

Application source: *Campus Wallet, Receipt Backup and Recovery - Full Lab Tutorial*, sections 1-2, Part A A1-A5 and Part C, by Kazi Golam Rabbany. The reference implementation is the starting point for this individual lab.

AI assistance was used for PowerShell command adaptation, troubleshooting, documentation, evidence packaging and validation. The student remains responsible for understanding and explaining the submitted code and results.

Versioning reference: [AWS S3 versioning workflows](https://docs.aws.amazon.com/AmazonS3/latest/userguide/versioning-workflows.html).
