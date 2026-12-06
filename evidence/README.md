# Endterm evidence

RUN_ID: `CWFB-S23068095-RUN01`.

Main demonstration file: `adfbfa9e-33b0-4536-98c3-88ffa758deb1` (`sample.txt`, 54 bytes).

## Original screenshots

| File | Evidence |
|---|---|
| [screenshots/01-tool-versions.png](screenshots/01-tool-versions.png) | Docker, Compose, Git and AWS CLI versions |
| [screenshots/02-env-excluded-from-git.png](screenshots/02-env-excluded-from-git.png) | .env ignored and not tracked |
| [screenshots/03-minio-versioning-enabled.png](screenshots/03-minio-versioning-enabled.png) | MinIO bucket versioning enabled |
| [screenshots/04-yugabyte-ready.png](screenshots/04-yugabyte-ready.png) | YSQL accepting connections on port 5433 |
| [screenshots/05-four-services-running.png](screenshots/05-four-services-running.png) | MinIO, yb1, api and one backup worker running |
| [screenshots/06-health-run-id.png](screenshots/06-health-run-id.png) | HTTP 200 health response with the current RUN_ID |
| [screenshots/07-upload-response.png](screenshots/07-upload-response.png) | Upload response with file_id, RUN_ID and SHA-256 |
| [screenshots/08-catalogue-verified.png](screenshots/08-catalogue-verified.png) | File BACKED_UP and backup job VERIFIED, attempt 1 |
| [screenshots/09-worker-verification-log.png](screenshots/09-worker-verification-log.png) | Worker log records verified backups |
| [screenshots/10-backup-objects-and-hashes.png](screenshots/10-backup-objects-and-hashes.png) | Original and backup objects, download and matching hashes |
| [screenshots/11-original-loss-and-404.png](screenshots/11-original-loss-and-404.png) | Original deletion and final corrected HeadObject returning 404 |
| [screenshots/12-restore-identical-bytes.png](screenshots/12-restore-identical-bytes.png) | RESTORED response, hashes, binary comparison and RESTORE TEST PASSED |
| [screenshots/13-original-integration-test.png](screenshots/13-original-integration-test.png) | Original manual integration run: 1 passed, 2 warnings in 1.72s |

The PNGs are byte-for-byte copies of the original screenshots. The screenshot of the open `.env` file is excluded. Screenshot 11 contains an earlier PowerShell syntax error followed by the corrected HeadObject command and its final 404 result; the final result is the loss evidence.

## Test results and current state

- Original manual run: **1 passed, 2 warnings in 1.72s**, preserved in screenshot 13.
- Packaging rerun: **1 passed, 2 warnings in 2.08s**, exit code **0**, with the exact stdout/stderr in [the raw log](tests/pytest-packaging-rerun.txt) and timestamps in [its metadata](tests/pytest-packaging-rerun.json).
- The test rerun creates and recovers a separate test file; it does not delete the main demonstration backup.
- [Runtime request checks](runtime-checks.json): health 200, restored catalogue, equal local hashes, invalid token 401, empty upload 422, oversize upload 413 and anonymous MinIO backup access 403.
- [Signed S3 checks](current_objects.json): original 404, backup 200 and restored 200; available copies have 54 bytes.
- [Compose status](compose-status.txt), [worker log](worker-log.txt) and [software versions](software_versions.json).

## File integrity and provenance

- [Local evidence copies](files/) and [SHA256SUMS](files/SHA256SUMS.txt) preserve the original, downloaded backup and restored bytes.
- [Screenshot manifest](screenshots_manifest.csv) records source filenames, capture times, sizes and image hashes.
- [Run manifest](run_manifest.json) records the student identity, RUN_ID, file ID, application source baseline and the two actual test runs.
- `endterm` and `endterm-pre-defense` resolve to the packaging commit. The application source baseline is recorded separately, so the committed manifest does not depend on its own hash.

The application follows the supplied Full Lab Tutorial, Part C. The screenshots are from the student's manual session; the additional validation, packaging rerun and documentation used AI assistance. Report and presentation files are omitted from this checkpoint at the owner's request.
