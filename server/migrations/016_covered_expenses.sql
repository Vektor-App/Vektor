-- What the line and the reserve have covered of each expense "for people and the
-- unexpected" of a closed period: a correction of it changes the reserve by that
-- part. closed_*: when the period closed, or when it was counted after that.
-- amount: now, 0 when it is not an expense of the period any more. covered: now,
-- of closed_amount. added: what it has got since then, [[amount, covered], …].
-- Only for the server.
CREATE TABLE covered_expenses (
  user_id uuid NOT NULL REFERENCES users,
  transaction_id uuid NOT NULL,
  period_id uuid NOT NULL,
  closed_amount bigint NOT NULL,
  closed_covered bigint NOT NULL,
  amount bigint NOT NULL CHECK (amount >= 0),
  covered bigint NOT NULL,
  added jsonb NOT NULL DEFAULT '[]',
  PRIMARY KEY (user_id, transaction_id, period_id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  FOREIGN KEY (user_id, period_id) REFERENCES periods,
  CHECK (closed_covered BETWEEN 0 AND closed_amount),
  CHECK (covered BETWEEN 0 AND closed_covered)
);

CREATE INDEX covered_expenses_period_id
  ON covered_expenses (user_id, period_id);

-- It was not written before, so it is computed as it was when each period
-- closed. The payout that closed it: of several on one day the first, because a
-- period without a day starts and ends there too.
WITH closed AS (
  SELECT p.*, (
      SELECT greatest(p.start_date, least(o.expected_date, o.actual_date) - 1)
      FROM payouts o
      WHERE o.user_id = p.user_id AND o.actual_date = p.end_date
      ORDER BY o.expected_date LIMIT 1
    ) AS last_day
  FROM periods p
  WHERE p.kind = 'regular' AND p.status = 'closed'
), funds AS (
  SELECT p.user_id, p.id, coalesce(-(
      SELECT sum(r.amount) FROM reserve_entries r
      WHERE r.user_id = p.user_id AND r.period_id = p.id AND r.kind = 'consume'
    ), 0) AS consumed, coalesce((
      -- Only for the period.
      SELECT CASE WHEN d.change->>'type' = 'skip' THEN 0
        ELSE (d.change->'amount'->>'minor')::bigint END
      FROM deviations d
      JOIN plan_items i ON i.user_id = d.user_id AND i.id = d.item_id
      WHERE d.user_id = p.user_id AND d.period_id = p.id
        AND i.kind = 'peopleLine' AND d.change->>'type' IN ('skip', 'setAmount')
      ORDER BY d.rev DESC LIMIT 1
    ), (
      -- The last version by then that is not undone. An undo takes back the last
      -- one before it that is still there.
      SELECT (v.data->'amount'->>'minor')::bigint
      FROM plan_versions v
      JOIN plan_items i ON i.user_id = v.user_id AND i.id = v.item_id
      WHERE v.user_id = p.user_id AND i.kind = 'peopleLine'
        AND v.kind <> 'undo' AND v.effective_from <= p.last_day
        AND NOT EXISTS (
          SELECT 1 FROM plan_versions u
          WHERE u.user_id = v.user_id AND u.item_id = v.item_id
            AND u.seq > v.seq AND 0 < (
              SELECT sum(CASE WHEN w.kind = 'undo' THEN 1 ELSE -1 END)
              FROM plan_versions w
              WHERE w.user_id = v.user_id AND w.item_id = v.item_id
                AND w.seq > v.seq AND w.seq <= u.seq
            )
        )
      ORDER BY v.effective_from DESC, v.seq DESC LIMIT 1
    ), 0) AS line
  FROM closed p
), expenses AS (
  -- What it was then, by its history, and what it is now. 0: not one of these.
  SELECT t.user_id, t.id, p.id AS period_id, t.occurred_on,
    CASE WHEN (
      SELECT h.became->>'type' FROM transaction_history h
      WHERE h.user_id = t.user_id AND h.transaction_id = t.id
        AND h.field = 'assignment' AND h.rev < p.rev
      ORDER BY h.rev DESC LIMIT 1
    ) = 'peopleUnexpected'
      AND (t.deleted_at IS NULL OR t.deleted_at > p.closed_at)
    THEN -coalesce((
      SELECT (h.was->>'minor')::bigint FROM transaction_history h
      WHERE h.user_id = t.user_id AND h.transaction_id = t.id
        AND h.field = 'amount' AND h.rev > p.rev
      ORDER BY h.rev LIMIT 1
    ), t.remaining, t.amount) ELSE 0 END AS then_amount,
    CASE WHEN t.assignment->>'type' = 'peopleUnexpected'
      AND t.deleted_at IS NULL AND t.merged_into IS NULL
      AND t.status <> 'cancelled'
      AND NOT EXISTS (
        SELECT 1 FROM review_items i
        WHERE i.user_id = t.user_id AND i.transaction_id = t.id
          AND i.kind = 'duplicate' AND i.status = 'waiting'
      )
    THEN -coalesce(t.remaining, t.amount) ELSE 0 END AS amount
  FROM transactions t
  JOIN closed p ON p.user_id = t.user_id
    AND t.occurred_on >= p.start_date AND t.occurred_on < p.end_date
  WHERE coalesce(t.remaining, t.amount) < 0
), covered AS (
  -- The line and then the reserve cover the expenses in the order of their days.
  SELECT e.*, greatest(0, least(e.then_amount, f.line + f.consumed - (
      sum(e.then_amount) OVER (
        PARTITION BY e.user_id, e.period_id ORDER BY e.occurred_on, e.id
      ) - e.then_amount
    ))) AS then_covered
  FROM expenses e
  JOIN funds f ON f.user_id = e.user_id AND f.id = e.period_id
)
-- One that is for something else by now has not given its part back, so it does
-- not get it again when it is for people again. One that came later had none.
INSERT INTO covered_expenses (user_id, transaction_id, period_id, closed_amount,
  closed_covered, amount, covered)
SELECT user_id, id, period_id, closed_amount,
  least(then_covered, closed_amount), amount, least(then_covered, closed_amount)
FROM (
  SELECT *, CASE WHEN amount > 0 THEN amount ELSE then_amount END
    AS closed_amount
  FROM covered
) c
WHERE closed_amount > 0;
