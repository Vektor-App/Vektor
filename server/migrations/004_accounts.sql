-- The user is in every key, so a row cannot refer to a row of another user.
CREATE TABLE accounts (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  name text NOT NULL,
  type text NOT NULL CHECK (type IN ('everyday', 'savings')),
  currency_role text NOT NULL CHECK (currency_role IN ('primary', 'second')),
  status text NOT NULL CHECK (status IN ('active', 'archived')),
  archived_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);

-- One event, two sides. The sides are added below, after transactions.
CREATE TABLE transfers (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  debit_tx uuid,
  credit_tx uuid,
  assignment jsonb,
  by_rule boolean NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);

-- A transaction in a transfer has its assignment there.
CREATE TABLE transactions (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  account_id uuid NOT NULL,
  amount bigint NOT NULL,
  occurred_at timestamptz,
  occurred_on date NOT NULL,
  source text NOT NULL CHECK (source IN ('notification', 'statement', 'manual')),
  source_ref uuid,
  notification_key text,
  external_id text,
  statement_key text,
  status text NOT NULL CHECK (status IN ('hold', 'posted', 'cancelled')),
  hold_kept_at timestamptz,
  kind text NOT NULL CHECK (kind IN ('everyday', 'large', 'discrepancy')),
  assignment jsonb,
  transfer_id uuid,
  merged_into uuid,
  discrepancy_of_snapshot uuid,
  remaining bigint,
  merchant text,
  statement_line text,
  deleted_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, source_ref),
  UNIQUE (user_id, statement_key),
  FOREIGN KEY (user_id, account_id) REFERENCES accounts,
  FOREIGN KEY (user_id, transfer_id) REFERENCES transfers,
  FOREIGN KEY (user_id, merged_into) REFERENCES transactions,
  CHECK (transfer_id IS NULL OR assignment IS NULL)
);

ALTER TABLE transfers
  ADD FOREIGN KEY (user_id, debit_tx) REFERENCES transactions,
  ADD FOREIGN KEY (user_id, credit_tx) REFERENCES transactions;

-- moment_rank: 0 for the end of a statement day, 1 for an exact moment.
CREATE TABLE balance_snapshots (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  account_id uuid NOT NULL,
  amount bigint NOT NULL,
  kind text NOT NULL CHECK (kind IN ('available', 'posted')),
  source text NOT NULL CHECK (source IN ('notification', 'statement', 'manual')),
  moment timestamptz NOT NULL,
  moment_rank integer NOT NULL CHECK (moment_rank IN (0, 1)),
  recorded_at timestamptz NOT NULL,
  transaction_id uuid,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, account_id) REFERENCES accounts,
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions
);

ALTER TABLE transactions
  ADD FOREIGN KEY (user_id, discrepancy_of_snapshot)
    REFERENCES balance_snapshots;

CREATE TABLE transaction_history (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  at timestamptz NOT NULL,
  field text NOT NULL,
  was jsonb,
  became jsonb,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions
);

-- No column for the text of a notification: it stays on the phone.
CREATE TABLE review_items (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  kind text NOT NULL CHECK (
    kind IN ('large', 'unrecognized', 'duplicate', 'discrepancy')
  ),
  reason text CHECK (reason IN ('notParsed', 'unbound')),
  status text NOT NULL CHECK (
    status IN ('waiting', 'reviewed', 'dismissed', 'resolved')
  ),
  transaction_id uuid,
  other_transaction_id uuid,
  package text,
  device_id uuid,
  device_name text,
  source_ref uuid,
  posted_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  FOREIGN KEY (user_id, other_transaction_id) REFERENCES transactions
);

-- For the foreign keys: without them the delete of a row reads all rows of the
-- user that could refer to it.
CREATE INDEX transfers_debit_tx ON transfers (user_id, debit_tx);
CREATE INDEX transfers_credit_tx ON transfers (user_id, credit_tx);
CREATE INDEX transactions_account_id ON transactions (user_id, account_id);
CREATE INDEX transactions_transfer_id ON transactions (user_id, transfer_id);
CREATE INDEX transactions_merged_into ON transactions (user_id, merged_into);
CREATE INDEX transactions_discrepancy_of_snapshot
  ON transactions (user_id, discrepancy_of_snapshot);
CREATE INDEX balance_snapshots_account_id
  ON balance_snapshots (user_id, account_id);
CREATE INDEX balance_snapshots_transaction_id
  ON balance_snapshots (user_id, transaction_id);
CREATE INDEX transaction_history_transaction_id
  ON transaction_history (user_id, transaction_id);
CREATE INDEX review_items_transaction_id
  ON review_items (user_id, transaction_id);
CREATE INDEX review_items_other_transaction_id
  ON review_items (user_id, other_transaction_id);
