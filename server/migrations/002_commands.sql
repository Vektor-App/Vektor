-- rev is the one of the command, result its answer.
CREATE TABLE applied_commands (
  user_id uuid NOT NULL REFERENCES users,
  command_id uuid NOT NULL,
  session_id uuid NOT NULL,
  rev bigint NOT NULL,
  result jsonb,
  applied_at timestamptz NOT NULL,
  PRIMARY KEY (user_id, command_id)
);

-- One row per entity: its last change.
CREATE TABLE change_log (
  user_id uuid NOT NULL REFERENCES users,
  rev bigint NOT NULL,
  entity text NOT NULL,
  entity_id uuid NOT NULL,
  op text NOT NULL CHECK (op IN ('upsert', 'delete')),
  PRIMARY KEY (user_id, entity, entity_id),
  UNIQUE (user_id, rev)
);
