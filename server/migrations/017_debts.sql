-- Debts with people outside the app (UC-20). Their names are personal data of
-- third persons.
CREATE TABLE counterparties (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  name text NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'archived')),
  archived_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);

-- transaction_id: the money is of this transaction, whose assignment is the
-- record. The amount and the date are those of it then. Null: cash, or before
-- the app.
CREATE TABLE debt_records (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  counterparty_id uuid NOT NULL,
  kind text NOT NULL
    CHECK (kind IN ('lent', 'borrowed', 'returnedToMe', 'returnedByMe')),
  amount bigint NOT NULL CHECK (amount > 0),
  date date NOT NULL,
  expected_date date,
  transaction_id uuid,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, counterparty_id) REFERENCES counterparties,
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions
);

CREATE INDEX debt_records_counterparty_id
  ON debt_records (user_id, counterparty_id);
CREATE INDEX debt_records_transaction_id
  ON debt_records (user_id, transaction_id);
