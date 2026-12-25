-- When the user has marked the payment: what was paid before a payout does not
-- need its money. Null for the marks of an older server.
ALTER TABLE item_marks ADD COLUMN marked_at timestamptz;
