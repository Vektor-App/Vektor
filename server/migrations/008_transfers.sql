-- The account of the side that is not visible yet, when it is known: only a
-- transaction of this account can be the second side.
ALTER TABLE transfers
  ADD COLUMN other_account uuid,
  ADD FOREIGN KEY (user_id, other_account) REFERENCES accounts;

CREATE INDEX transfers_other_account ON transfers (user_id, other_account);
