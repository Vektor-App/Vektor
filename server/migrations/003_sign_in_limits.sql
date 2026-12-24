-- Null when no user has the login: what was typed may be a password.
ALTER TABLE auth_events ALTER COLUMN login DROP NOT NULL;

-- A column may be replaced here because the table is empty: the versions before
-- this one do not use it.
ALTER TABLE login_throttle
  DROP COLUMN login,
  ADD COLUMN login_hash bytea PRIMARY KEY,
  ADD COLUMN last_failed_at timestamptz NOT NULL,
  ADD COLUMN lock_logged boolean NOT NULL;
