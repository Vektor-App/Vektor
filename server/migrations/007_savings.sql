-- What changed a goal or the cushion besides the transfers to it. target is
-- {"type": "goal", "itemId": …} or {"type": "cushion"}. amount has its sign:
-- a spend and a withdrawal are negative, their cancellation is positive, a move
-- is a row for each side, a passed deadline is 0. was and became are the
-- accumulated amount before and after.
CREATE TABLE savings_events (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  target jsonb NOT NULL,
  kind text NOT NULL CHECK (
    kind IN ('spent', 'withdrawal', 'cancel', 'move', 'deadline_passed')
  ),
  amount bigint NOT NULL,
  reason text,
  was bigint NOT NULL,
  became bigint NOT NULL,
  recovery_date date,
  transaction_id uuid,
  at timestamptz NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  CHECK (became = was + amount AND was >= 0 AND became >= 0)
);

-- "A transfer of this amount to to_account is for target." Without from_account
-- it can come from any account.
CREATE TABLE transfer_rules (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  to_account uuid NOT NULL,
  from_account uuid,
  amount bigint NOT NULL CHECK (amount > 0),
  target jsonb NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, to_account) REFERENCES accounts,
  FOREIGN KEY (user_id, from_account) REFERENCES accounts
);

CREATE INDEX savings_events_transaction_id
  ON savings_events (user_id, transaction_id);
CREATE INDEX transfer_rules_to_account ON transfer_rules (user_id, to_account);
CREATE INDEX transfer_rules_from_account
  ON transfer_rules (user_id, from_account);
