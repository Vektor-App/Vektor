-- What-if scenarios (UC-19). changes: a list of ScenarioChange. They name plan
-- items that can be deleted since. CASCADE: an older server does not know the
-- table when it deletes a user.
CREATE TABLE scenarios (
  user_id uuid NOT NULL REFERENCES users ON DELETE CASCADE,
  id uuid NOT NULL,
  name text NOT NULL,
  enabled boolean NOT NULL,
  changes jsonb NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);
