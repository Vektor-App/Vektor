-- device_id: the phone that caught the notification. Two phones of a user can
-- catch one purchase. own_amount and own_status: what this record itself says,
-- when the records merged into it say something else. recorded_rev: the rev of
-- the user before it was recorded; a balance with a higher one knows it.
ALTER TABLE transactions
  ADD COLUMN device_id uuid,
  ADD COLUMN own_amount bigint,
  ADD COLUMN own_status text CHECK (own_status IN ('hold', 'posted')),
  ADD COLUMN recorded_rev bigint NOT NULL DEFAULT 0;

-- amount is the whole difference of a balance, remaining is computed from it and
-- from what came late. The records so far count as known, so what is left of the
-- old differences is all that there is.
UPDATE transactions SET amount = remaining
WHERE remaining IS NOT NULL AND remaining <> amount;

-- The records that were there and were not in the calculation when a balance was
-- recorded. instead_id: the one that counted instead of a merged one or of a
-- possible duplicate, or the record itself when it was after the balance.
CREATE TABLE unseen_records (
  user_id uuid NOT NULL REFERENCES users,
  snapshot_id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  instead_id uuid NOT NULL,
  PRIMARY KEY (user_id, snapshot_id, transaction_id),
  FOREIGN KEY (user_id, snapshot_id) REFERENCES balance_snapshots,
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  FOREIGN KEY (user_id, instead_id) REFERENCES transactions
);

CREATE INDEX unseen_records_transaction_id
  ON unseen_records (user_id, transaction_id);
CREATE INDEX unseen_records_instead_id
  ON unseen_records (user_id, instead_id);

-- Of a possible duplicate that was entered by hand: what the user has said it
-- was for, {"assignment": …, "otherAccountId": …}. It waits for the decision.
ALTER TABLE review_items ADD COLUMN purpose jsonb;

-- The transactions that the user called different.
CREATE TABLE dismissed_pairs (
  user_id uuid NOT NULL REFERENCES users,
  tx_a uuid NOT NULL,
  tx_b uuid NOT NULL,
  at timestamptz NOT NULL,
  PRIMARY KEY (user_id, tx_a, tx_b),
  FOREIGN KEY (user_id, tx_a) REFERENCES transactions,
  FOREIGN KEY (user_id, tx_b) REFERENCES transactions
);

CREATE INDEX dismissed_pairs_tx_b ON dismissed_pairs (user_id, tx_b);
