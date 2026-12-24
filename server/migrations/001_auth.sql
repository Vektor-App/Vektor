-- The settings stay null until the initial setup of the user (UC-2).
CREATE TABLE users (
  id uuid PRIMARY KEY,
  login text NOT NULL UNIQUE,
  password_hash text NOT NULL,
  password_temporary boolean NOT NULL,
  temp_password_expires_at timestamptz,
  language text,
  primary_currency text,
  second_currency text,
  time_zone text,
  threshold_primary bigint,
  threshold_second bigint,
  modules text[] NOT NULL DEFAULT '{}',
  setup_step text NOT NULL DEFAULT 'language',
  rev bigint NOT NULL DEFAULT 0,
  last_sign_in_at timestamptz,
  CHECK (password_temporary = (temp_password_expires_at IS NOT NULL))
);

-- user_id, device_id and device_name are null after the user is deleted.
CREATE TABLE sessions (
  id uuid PRIMARY KEY,
  token_hash bytea NOT NULL UNIQUE,
  user_id uuid REFERENCES users,
  device_id uuid,
  device_name text,
  temporary boolean NOT NULL,
  created_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL,
  ended_at timestamptz,
  end_reason text CHECK (
    end_reason IN (
      'logout', 'terminated', 'password_changed', 'reset', 'idle',
      'user_deleted', 'temp_expired'
    )
  ),
  rev bigint NOT NULL DEFAULT 0,
  CHECK ((ended_at IS NULL) = (end_reason IS NULL))
);

CREATE INDEX sessions_user_id ON sessions (user_id);

-- login is what was typed at sign-in, so it may belong to no user.
CREATE TABLE auth_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  at timestamptz NOT NULL,
  kind text NOT NULL,
  login text NOT NULL,
  user_id uuid REFERENCES users,
  session_id uuid,
  end_reason text,
  device_id uuid,
  ip text
);

CREATE INDEX auth_events_at ON auth_events (at);
CREATE INDEX auth_events_user_id ON auth_events (user_id);

CREATE TABLE login_throttle (
  login text PRIMARY KEY,
  failed_count integer NOT NULL,
  locked_until timestamptz
);
