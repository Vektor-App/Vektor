-- What went to the contingency reserve and out of it when a period closed, and
-- the corrections after that. amount has its sign, was and became are the
-- reserve before and after. The open period is not here: its expenses are
-- computed.
CREATE TABLE reserve_entries (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  kind text NOT NULL CHECK (kind IN ('replenish', 'consume', 'correction')),
  amount bigint NOT NULL,
  period_id uuid,
  was bigint NOT NULL,
  became bigint NOT NULL,
  at timestamptz NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, period_id) REFERENCES periods,
  CHECK (became = was + amount AND was >= 0 AND became >= 0)
);

CREATE INDEX reserve_entries_period_id
  ON reserve_entries (user_id, period_id);
