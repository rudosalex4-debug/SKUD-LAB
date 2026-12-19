BEGIN;
CREATE TABLE IF NOT EXISTS phone_sessions (
    token_hash text PRIMARY KEY,
    code text UNIQUE,
    expires_at timestamptz NOT NULL,
    user_id bigint UNIQUE REFERENCES employees(id),
    CHECK ((code IS NULL) <> (user_id IS NULL))
);
GRANT USAGE ON SCHEMA public TO access;
GRANT SELECT, INSERT, UPDATE, DELETE ON phone_sessions TO access;
ALTER TABLE audit DROP CONSTRAINT IF EXISTS audit_action_check;
ALTER TABLE audit ADD CONSTRAINT audit_action_check CHECK (action IN ('create','block','enable','link'));
COMMIT;
