-- Two users who keep shared expenses together (UC-22). A member is null after
-- the deletion of the account. currency: the common one, from the acceptance
-- on. default_shares: {type: equal} or {type: percent, a}, a: of user_a.
CREATE TABLE pairs (
  id uuid PRIMARY KEY,
  user_a uuid REFERENCES users,
  user_b uuid REFERENCES users,
  status text NOT NULL
    CHECK (status IN ('invited', 'active', 'declined', 'broken')),
  invited_by uuid REFERENCES users,
  invited_at timestamptz NOT NULL,
  currency text,
  default_shares jsonb NOT NULL DEFAULT '{"type": "equal"}',
  CHECK (user_a <> user_b),
  CHECK ((currency IS NULL) = (status IN ('invited', 'declined'))),
  CHECK (status = 'broken' OR num_nulls(user_a, user_b, invited_by) = 0)
);

-- A broken pair keeps its ledger, and the two can be linked again.
CREATE UNIQUE INDEX pairs_members
  ON pairs (least(user_a, user_b), greatest(user_a, user_b))
  WHERE status <> 'broken';
CREATE INDEX pairs_user_a ON pairs (user_a);
CREATE INDEX pairs_user_b ON pairs (user_b);
