# Viva preparation

Locate each answer in the code and be ready to modify it yourself.

| Question | Explanation |
| --- | --- |
| Why SHA-256 and a UUID? | UUID identifies a catalogue record. SHA-256 checks bytes. Identical content can have different UUIDs and equal hashes. |
| What is 5 * 1024 * 1024? | Five mebibytes in bytes, 5,242,880. Neither multiplication converts bytes to bits. |
| Where are bytes and metadata? | MinIO holds bytes. files stores identity, keys, size and hash. backup_jobs stores status, owner, attempts and lease. |
| Why hash after copying? | Download the copied backup and compare its bytes against the catalogue hash before recording success. |
| What does VERIFIED mean? | The worker checked the copied backup. Wait for it before deleting an original. |
| What makes wallet updates atomic? | Ordered FOR UPDATE locks, balance check, both balance updates, transfer, two ledger entries and pending receipt row share one SQL transaction. |
| What stops duplicate debits? | Existing-transfer lookup and UNIQUE(run_id,idempotency_key). Replay returns the same UUID with HTTP 200. |
| Is changed payload checked? | The reference does not fingerprint the body. Reusing a key returns its prior transfer. |
| How did the race end? | One 80.00 transfer succeeded, one returned 409. Sender retained 20.00; exactly one transfer posted. |
| Does a receipt debit again? | No. The worker reads committed data and serializes deterministic JSON. |
| What if a worker stops? | Another claims the same stale RUNNING job after lease expiry. attempts increases. |
| Is there heartbeat renewal? | No. A slow worker can outlive the 15-second lease. |
| Can the stale owner complete? | SQL completion checks worker_id and RUNNING. Another owner's completion cannot be overwritten. This does not fence all S3 writes or distinguish claim generations under reused worker IDs. |
| How does restore work? | Verify the backup, copy to restored/, read back and hash, update catalogue, download and compare bytes. |
| Is one Raft leader responsible for all SQL? | No. Each tablet has a leader. yb_servers() shows membership. |
| Why do two node failures break writes? | RF3 needs a majority of two replicas; one remaining replica is insufficient. |
| Is a Docker volume a backup? | It survives container replacement, but volume deletion or host loss destroys the bytes. |
| What are the consistency boundaries? | The financial SQL commit is atomic. Receipt/backup S3 writes and SQL metadata are separate operations. |
| What do load timings measure? | Transfer HTTP responses for 50 requests per level, not all asynchronous backup completion. |
| What did you change? | Local configuration, PowerShell use, replay-status correction, startup troubleshooting and recorded experiments. Core code follows the tutorial. |

AI disclosure: Codex помогал конвертировать команды для powershell и исправления Errors во время выполнения.
