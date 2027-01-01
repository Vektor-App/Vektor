-- A ledger is in the currency of its invitation, which can be the second one of
-- a member. Null only in an invitation of an older server, after a rollback: it
-- is the primary one of invited_by then.
ALTER TABLE pairs DROP CONSTRAINT pairs_check1;
ALTER TABLE pairs ADD CONSTRAINT pairs_currency_known
  CHECK (currency IS NOT NULL OR status IN ('invited', 'declined'));

UPDATE pairs p SET currency = u.primary_currency FROM users u
WHERE u.id = p.invited_by AND p.status IN ('invited', 'declined');

-- For the devices of both members, each pair with a rev of its own.
INSERT INTO change_log (user_id, rev, entity, entity_id, op)
SELECT u.id, u.rev + row_number() OVER (PARTITION BY u.id ORDER BY p.id),
  'pairs', p.id, 'upsert'
FROM pairs p JOIN users u ON u.id IN (p.user_a, p.user_b)
WHERE p.status IN ('invited', 'declined')
ON CONFLICT (user_id, entity, entity_id)
  DO UPDATE SET rev = excluded.rev, op = excluded.op;

UPDATE users u SET rev = l.rev
FROM (SELECT user_id, max(rev) AS rev FROM change_log GROUP BY user_id) l
WHERE l.user_id = u.id AND l.rev > u.rev;

-- The money of the record went from an account in another currency of the user,
-- or came to one.
ALTER TABLE shared_links
  ADD COLUMN is_other_currency boolean NOT NULL DEFAULT false;
