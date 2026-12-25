-- The transfers that were there when an extra contribution was added on top of
-- them, by their transactions. Null: it was added to the contribution only.
ALTER TABLE deviations ADD COLUMN after_transactions jsonb;
