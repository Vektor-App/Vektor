-- How the texts of a bank are read. body has no text of a notification. version
-- grows with every change.
CREATE TABLE templates (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  kind text NOT NULL CHECK (kind IN ('notification', 'statement')),
  body jsonb NOT NULL,
  version integer NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id)
);

-- The apps that are read on a phone, for each of its users. Without template_id
-- its template is deleted, without account_id its account is archived or
-- deleted.
CREATE TABLE notification_sources (
  user_id uuid NOT NULL REFERENCES users,
  id uuid NOT NULL,
  device_id uuid NOT NULL,
  device_name text NOT NULL,
  package text NOT NULL,
  app_label text NOT NULL,
  template_id uuid,
  account_id uuid,
  chosen_at timestamptz NOT NULL,
  last_notification_at timestamptz,
  silence_days integer NOT NULL,
  warning_hidden boolean NOT NULL,
  rev bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, id),
  UNIQUE (user_id, device_id, package),
  FOREIGN KEY (user_id, template_id) REFERENCES templates,
  FOREIGN KEY (user_id, account_id) REFERENCES accounts
);

CREATE INDEX notification_sources_template_id
  ON notification_sources (user_id, template_id);
CREATE INDEX notification_sources_account_id
  ON notification_sources (user_id, account_id);

-- An unrecognized notification is in the queue once.
CREATE UNIQUE INDEX review_items_source_ref
  ON review_items (user_id, source_ref);
