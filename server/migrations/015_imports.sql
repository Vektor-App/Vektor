-- The imported statements. The files stay on the devices. template_id has no
-- foreign key: a template can be deleted later.
CREATE TABLE imports (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  file_name text NOT NULL,
  file_hash text NOT NULL,
  period_from date NOT NULL,
  period_to date NOT NULL,
  line_count integer NOT NULL,
  template_id uuid NOT NULL,
  imported_at timestamptz NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, file_hash)
);

ALTER TABLE transactions
  ADD COLUMN import_id uuid,
  ADD FOREIGN KEY (user_id, import_id) REFERENCES imports;

-- date: the day of the statement. The moment is its end in the time zone of
-- that time.
ALTER TABLE balance_snapshots
  ADD COLUMN import_id uuid,
  ADD COLUMN date date,
  ADD FOREIGN KEY (user_id, import_id) REFERENCES imports;

-- Null: a line with only a date that the balance before this one may have.
ALTER TABLE unseen_records ALTER COLUMN instead_id DROP NOT NULL;
