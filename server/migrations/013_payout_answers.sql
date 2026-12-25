-- What a cut of "no payout" has replaced: the deviations that come back when the
-- payout came after all. Null: it is not such a cut.
ALTER TABLE deviations ADD COLUMN cut_from jsonb;

-- The `ConfirmPayout` that has created the payout: a device knows by it whether
-- it was its own. Null: it was before this migration.
ALTER TABLE payouts ADD COLUMN command_id uuid;
