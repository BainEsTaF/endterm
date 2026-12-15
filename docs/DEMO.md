# Ten-minute live demonstration (PowerShell 5.1)

Prepare Docker Desktop, local .env and the cluster before presenting. Import .env as described in DEPLOYMENT.md. Use fresh objects and keys to preserve earlier evidence.

## 0:00–1:00 — identity and health

```powershell
$env:COMPOSE_PROJECT_NAME = 'campus-wallet-backup'
$api = 'http://localhost:8000'
$headers = @{ 'X-Admin-Token' = $env:ADMIN_TOKEN }
$env:RUN_ID
git rev-parse HEAD
git rev-parse 'final-release^{}'
docker compose --profile cluster up -d
Invoke-RestMethod "$api/health"
docker compose ps
```

Explain the API, three SQL nodes, MinIO and two workers using slide 2. The manifest distinguishes the tested code commit from the documentation/evidence commit.

## 1:00–3:00 — accounts, transfer and ledger

```powershell
$suffix = [guid]::NewGuid().ToString('N').Substring(0,8)
$aliceBody = @{ owner_name="Demo-Alice-$env:RUN_ID-$suffix"; initial_balance='1000.00' } | ConvertTo-Json
$bobBody = @{ owner_name="Demo-Bob-$env:RUN_ID-$suffix"; initial_balance='100.00' } | ConvertTo-Json
$alice = Invoke-RestMethod -Method Post -Uri "$api/accounts" -Headers $headers -ContentType 'application/json' -Body $aliceBody
$bob = Invoke-RestMethod -Method Post -Uri "$api/accounts" -Headers $headers -ContentType 'application/json' -Body $bobBody
$paymentKey = "demo-$env:RUN_ID-$suffix"
$transferHeaders = @{ 'X-Admin-Token'=$env:ADMIN_TOKEN; 'Idempotency-Key'=$paymentKey }
$body = @{ from_account=$alice.account_id; to_account=$bob.account_id; amount='25.00' } | ConvertTo-Json
$first = Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$api/transfers" -Headers $transferHeaders -ContentType 'application/json' -Body $body
$first.StatusCode
$transfer = $first.Content | ConvertFrom-Json
$transfer | ConvertTo-Json -Depth 6
Invoke-RestMethod "$api/accounts" | Where-Object { $_.account_id -in @($alice.account_id,$bob.account_id) } | Format-Table account_id,owner_name,balance
Invoke-RestMethod "$api/ledger/$($transfer.transfer_id)" | Format-Table account_id,direction,amount
```

Show HTTP 201, balances 975.00/125.00 and one DEBIT plus one CREDIT. Explain the financial transaction and pending receipt record.

## 3:00–4:00 — same idempotency key

```powershell
$replay = Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$api/transfers" -Headers $transferHeaders -ContentType 'application/json' -Body $body
$replay.StatusCode
$repeat = $replay.Content | ConvertFrom-Json
$repeat.transfer_id -eq $transfer.transfer_id
Invoke-RestMethod "$api/accounts" | Where-Object { $_.account_id -in @($alice.account_id,$bob.account_id) } | Format-Table owner_name,balance
Invoke-RestMethod "$api/ledger/$($transfer.transfer_id)" | Format-Table direction,amount
```

Expect HTTP 200, True, unchanged balances and the same two entries.

## 4:00–6:00 — receipt and S3 hashes

```powershell
$receiptId = $transfer.receipt.file_id
$deadline = (Get-Date).AddSeconds(45)
do {
    $receipt = Invoke-RestMethod "$api/files/$receiptId"
    if ($receipt.backup_job.status -eq 'VERIFIED') { break }
    Start-Sleep -Seconds 1
} while ((Get-Date) -lt $deadline)
if ($receipt.backup_job.status -ne 'VERIFIED') { throw 'Receipt backup not verified' }
$receipt | ConvertTo-Json -Depth 6
$demoDir = Join-Path $env:TEMP "campus-wallet-demo-$suffix"
New-Item -ItemType Directory -Path $demoDir -Force | Out-Null
curl.exe -f -sS -L "$api/files/$receiptId/download/original" -o "$demoDir/receipt-original.json"
if ($LASTEXITCODE -ne 0) { throw 'Original receipt download failed' }
curl.exe -f -sS -L "$api/files/$receiptId/download/backup" -o "$demoDir/receipt-backup.json"
if ($LASTEXITCODE -ne 0) { throw 'Backup receipt download failed' }
Get-FileHash "$demoDir/receipt-original.json","$demoDir/receipt-backup.json" -Algorithm SHA256
Get-Content -Raw "$demoDir/receipt-original.json"
aws s3 ls "s3://$env:S3_BUCKET/originals/$env:RUN_ID/receipts/$($transfer.transfer_id).json" --endpoint-url http://localhost:9000
aws s3 ls "s3://$env:S3_BUCKET/backups/$env:RUN_ID/$receiptId/" --recursive --endpoint-url http://localhost:9000
```

Show BACKED_UP, VERIFIED, equal hashes and receipt fields. The original receipt key uses the transfer UUID; the backup prefix uses the file UUID.

## 6:00–7:00 — fresh original loss and restore

```powershell
$sample = Join-Path $demoDir 'sample.txt'
[IO.File]::WriteAllText($sample,"Campus Wallet demo $env:RUN_ID $suffix",[Text.UTF8Encoding]::new($false))
$uploadedText = curl.exe -f -sS -X POST "$api/files?owner_name=demo" -H "X-Admin-Token: $env:ADMIN_TOKEN" -F "file=@$sample"
if ($LASTEXITCODE -ne 0) { throw 'Upload failed' }
$uploaded = $uploadedText | ConvertFrom-Json
$fileId = $uploaded.file_id
$deadline = (Get-Date).AddSeconds(45)
do {
    $details = Invoke-RestMethod "$api/files/$fileId"
    if ($details.backup_job.status -eq 'VERIFIED') { break }
    Start-Sleep -Seconds 1
} while ((Get-Date) -lt $deadline)
if ($details.backup_job.status -ne 'VERIFIED') { throw 'Backup not verified; do not delete' }
$details | ConvertTo-Json -Depth 6
$localHash = (Get-FileHash $sample -Algorithm SHA256).Hash.ToLowerInvariant()
if ($localHash -ne $details.file.sha256) { throw 'Catalogue checksum mismatch' }
$originalKey = aws s3api list-objects-v2 --bucket "$env:S3_BUCKET" --endpoint-url http://localhost:9000 --prefix "originals/$env:RUN_ID/$fileId/" --query 'Contents[0].Key' --output text
if ($LASTEXITCODE -ne 0 -or -not $originalKey.StartsWith("originals/$env:RUN_ID/$fileId/")) { throw 'Unexpected original key' }
docker compose exec -T api python scripts/simulate_loss.py "$originalKey"
aws s3api head-object --bucket "$env:S3_BUCKET" --key "$originalKey" --endpoint-url http://localhost:9000
```

The final command must return 404. Then:

```powershell
Invoke-RestMethod -Method Post -Uri "$api/files/$fileId/restore" -Headers $headers | ConvertTo-Json
$restored = Join-Path $demoDir 'restored-copy.txt'
curl.exe -f -sS -L "$api/files/$fileId/download/restored" -o "$restored"
if ($LASTEXITCODE -ne 0) { throw 'Restored download failed' }
Get-FileHash $sample,$restored -Algorithm SHA256
fc.exe /b "$sample" "$restored"
if ($LASTEXITCODE -eq 0) { 'RESTORE TEST PASSED' } else { throw 'Files differ or comparison failed' }
```

## 7:00–9:00 — failure evidence

Use slides 7–8 and full original screenshots. Follow job ccba4904-dd70-499b-a27b-16b960aef62a from RUNNING on worker-2, through its stop, to VERIFIED on worker-1 with attempts 1 then 2. Explain lease expiry and the owner check. This reverses the tutorial's worker labels while demonstrating the same takeover mechanism.

Show RF3, node stop commands, the actual timeout and recovery health. Explain per-tablet leaders and why one replica cannot form an RF3 majority. Membership SQL does not show tablet leadership. Use the saved failure evidence within the short live demonstration.

## 9:00–10:00 — results and contribution

Show slide 10 and raw load-c1/c5/c10.txt files. Explain throughput together with latency. Tests create funded accounts, all services share one host, and SQL/S3 have separate commit boundaries. Give the AI disclosure. Distinguish the tutorial source from configuration, debugging and experiments. Rehearse docs/VIVA.md before individual viva.
