-- Exchanges between the two currencies (UC-21). The rate is the pair of the
-- amounts, which are always those of the two transactions, like the accounts.
-- The date is that of the side in the primary currency. history: the amounts
-- before each correction, [{at, was: {from, to}, became: {from, to}}].
CREATE TABLE exchanges (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  from_account uuid NOT NULL,
  from_amount bigint NOT NULL CHECK (from_amount > 0),
  to_account uuid NOT NULL,
  to_amount bigint NOT NULL CHECK (to_amount > 0),
  date date NOT NULL,
  from_tx uuid,
  to_tx uuid,
  history jsonb NOT NULL DEFAULT '[]',
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, from_account) REFERENCES accounts,
  FOREIGN KEY (user_id, to_account) REFERENCES accounts,
  FOREIGN KEY (user_id, from_tx) REFERENCES transactions,
  FOREIGN KEY (user_id, to_tx) REFERENCES transactions
);

CREATE INDEX exchanges_from_tx ON exchanges (user_id, from_tx);
CREATE INDEX exchanges_to_tx ON exchanges (user_id, to_tx);
