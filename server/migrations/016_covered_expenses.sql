-- What the line and the reserve have covered of each expense "for people and the
-- unexpected" of a closed period: a correction of it changes the reserve by that
-- part. Only for the server.
CREATE TABLE covered_expenses (
  user_id uuid NOT NULL REFERENCES users,
  transaction_id uuid NOT NULL,
  period_id uuid NOT NULL,
  amount bigint NOT NULL,
  covered bigint NOT NULL,
  PRIMARY KEY (user_id, transaction_id),
  FOREIGN KEY (user_id, transaction_id) REFERENCES transactions,
  FOREIGN KEY (user_id, period_id) REFERENCES periods,
  CHECK (covered BETWEEN 0 AND amount)
);

CREATE INDEX covered_expenses_period_id
  ON covered_expenses (user_id, period_id);

-- It was not written before: more money in the reserve after a correction is
-- better than less, so all of it counts as covered.
INSERT INTO covered_expenses
  (user_id, transaction_id, period_id, amount, covered)
SELECT t.user_id, t.id, p.id, -coalesce(t.remaining, t.amount),
  -coalesce(t.remaining, t.amount)
FROM transactions t
JOIN periods p ON p.user_id = t.user_id
  AND t.occurred_on >= p.start_date AND t.occurred_on < p.end_date
WHERE p.kind = 'regular' AND p.status = 'closed'
  AND t.assignment->>'type' = 'peopleUnexpected'
  AND coalesce(t.remaining, t.amount) < 0
  AND t.deleted_at IS NULL AND t.merged_into IS NULL
  AND t.status <> 'cancelled';
