CREATE TABLE IF NOT EXISTS files (
    file_id UUID PRIMARY KEY,
    run_id TEXT NOT NULL,
    owner_name TEXT NOT NULL,
    original_name TEXT NOT NULL,
    file_kind TEXT NOT NULL CHECK (file_kind = 'UPLOAD'),
    original_key TEXT,
    backup_key TEXT,
    restored_key TEXT,
    sha256 TEXT,
    size_bytes BIGINT,
    status TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
 
CREATE TABLE IF NOT EXISTS backup_jobs (
    job_id UUID PRIMARY KEY,
    file_id UUID NOT NULL UNIQUE REFERENCES files(file_id),
    status TEXT NOT NULL CHECK (status IN ('PENDING', 'RUNNING', 'VERIFIED', 'FAILED')),
    worker_id TEXT,
    attempts INT NOT NULL DEFAULT 0,
    lease_until TIMESTAMPTZ,
    last_error TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
