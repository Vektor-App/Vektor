-- The ledger of a pair of joint payers (UC-23). `a` and `b` are its members, as
-- in `pairs`: a ledger says nothing of who they are, so it needs no change when
-- one of them deletes the account. The other one reads all of these three.
--
-- shares: {type: equal}, {type: percent, a} or {type: amounts, a, b}.
CREATE TABLE shared_expenses (
  id uuid PRIMARY KEY,
  pair_id uuid NOT NULL REFERENCES pairs ON DELETE CASCADE,
  amount bigint NOT NULL CHECK (amount > 0),
  date date NOT NULL,
  payer text NOT NULL CHECK (payer IN ('a', 'b')),
  shares jsonb NOT NULL,
  what_for text,
  deleted boolean NOT NULL DEFAULT false
);

CREATE INDEX shared_expenses_pair_id ON shared_expenses (pair_id);

-- payer: who gives the money to the other one.
CREATE TABLE settlements (
  id uuid PRIMARY KEY,
  pair_id uuid NOT NULL REFERENCES pairs ON DELETE CASCADE,
  amount bigint NOT NULL CHECK (amount > 0),
  date date NOT NULL,
  payer text NOT NULL CHECK (payer IN ('a', 'b')),
  deleted boolean NOT NULL DEFAULT false
);

CREATE INDEX settlements_pair_id ON settlements (pair_id);

-- was, became: only the fields that have changed. Without was: the record is
-- new.
CREATE TABLE shared_history (
  id uuid PRIMARY KEY,
  pair_id uuid NOT NULL REFERENCES pairs ON DELETE CASCADE,
  record_id uuid NOT NULL,
  member text NOT NULL CHECK (member IN ('a', 'b')),
  at timestamptz NOT NULL,
  was jsonb,
  became jsonb NOT NULL
);

CREATE INDEX shared_history_pair_id ON shared_history (pair_id);

-- Whose money a record is: a transaction of the user. Only of the user, the
-- other member never learns that there is one. amount, date: those of the
-- transaction when the record was last compared with it. is_author: the user
-- has made the record of it, so it follows the transaction.
CREATE TABLE shared_links (
  user_id uuid NOT NULL REFERENCES users,
  record_id uuid NOT NULL,
  pair_id uuid NOT NULL REFERENCES pairs ON DELETE CASCADE,
  transaction_id uuid,
  amount bigint NOT NULL,
  date date NOT NULL,
  is_author boolean NOT NULL,
  PRIMARY KEY (user_id, record_id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions
);

CREATE INDEX shared_links_transaction_id
  ON shared_links (user_id, transaction_id);
