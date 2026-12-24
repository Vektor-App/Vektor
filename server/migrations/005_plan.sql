CREATE TABLE plan_items (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  kind text NOT NULL CHECK (
    kind IN (
      'incomeSchedule', 'expectedIncome', 'mandatoryPayment',
      'everydaySpending', 'yearlyEvent', 'peopleLine', 'reserveAccount',
      'goal', 'cushion', 'priorities'
    )
  ),
  status text NOT NULL CHECK (status IN ('active', 'archived', 'deleted')),
  archived_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);

-- seq counts the versions of one item. An undo is a version too: it cancels the
-- last one that is not cancelled yet.
CREATE TABLE plan_versions (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  item_id uuid NOT NULL,
  seq integer NOT NULL,
  kind text NOT NULL CHECK (kind IN ('added', 'changed', 'deleted', 'undo')),
  effective_from date NOT NULL,
  reason text,
  data jsonb,
  was jsonb,
  goal_dates jsonb,
  created_at timestamptz NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, item_id, seq),
  FOREIGN KEY (user_id, item_id) REFERENCES plan_items,
  CHECK (kind NOT IN ('added', 'changed') OR data IS NOT NULL)
);

CREATE TABLE payouts (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  expected_date date NOT NULL,
  actual_date date NOT NULL,
  amount bigint NOT NULL,
  transaction_id uuid,
  expected_at_confirm jsonb,
  forecast_at_prev_open jsonb,
  no_payout boolean NOT NULL,
  history jsonb,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, expected_date),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions
);

-- payout_id: the payout that opened the period, the initial one has none.
-- end_date: the first day of the next period.
CREATE TABLE periods (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  kind text NOT NULL CHECK (kind IN ('initial', 'regular')),
  status text NOT NULL CHECK (status IN ('open', 'closed')),
  start_date date NOT NULL,
  end_date date,
  payout_id uuid,
  allocation jsonb,
  next_expected_date date,
  next_forecast jsonb,
  goal_dates jsonb,
  closed_at timestamptz,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, payout_id) REFERENCES payouts,
  CHECK ((kind = 'initial') = (payout_id IS NULL)),
  CHECK ((status = 'closed') = (end_date IS NOT NULL)),
  CHECK ((status = 'closed') = (closed_at IS NOT NULL))
);

CREATE UNIQUE INDEX periods_open ON periods (user_id) WHERE status = 'open';
CREATE UNIQUE INDEX periods_initial ON periods (user_id)
  WHERE kind = 'initial';

-- Keyed by the occurrence, not by the period (D-14). period_id is null while
-- the period of a payment that was paid in advance is not open.
CREATE TABLE item_marks (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  item_id uuid NOT NULL,
  occurrence date NOT NULL,
  period_id uuid,
  mark text NOT NULL CHECK (
    mark IN ('paid', 'skipped', 'outside', 'carried', 'not_marked')
  ),
  transaction_id uuid,
  carried_to uuid,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, item_id, occurrence),
  FOREIGN KEY (user_id, item_id) REFERENCES plan_items,
  FOREIGN KEY (user_id, period_id) REFERENCES periods,
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  FOREIGN KEY (user_id, carried_to) REFERENCES periods
);

CREATE TABLE deviations (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  period_id uuid NOT NULL,
  item_id uuid NOT NULL,
  occurrence date,
  change jsonb NOT NULL,
  reason text,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  FOREIGN KEY (user_id, period_id) REFERENCES periods,
  FOREIGN KEY (user_id, item_id) REFERENCES plan_items
);

-- Of the other foreign keys: plan_versions and item_marks find an item by their
-- unique keys.
CREATE INDEX payouts_transaction_id ON payouts (user_id, transaction_id);
CREATE INDEX periods_payout_id ON periods (user_id, payout_id);
CREATE INDEX item_marks_period_id ON item_marks (user_id, period_id);
CREATE INDEX item_marks_transaction_id ON item_marks (user_id, transaction_id);
CREATE INDEX item_marks_carried_to ON item_marks (user_id, carried_to);
CREATE INDEX deviations_period_id ON deviations (user_id, period_id);
CREATE INDEX deviations_item_id ON deviations (user_id, item_id);
