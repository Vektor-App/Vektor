-- What was set aside for a goal or the cushion before it was added. It is taken
-- back with the opposite amount when the creation is undone.
ALTER TABLE savings_events
  DROP CONSTRAINT savings_events_kind_check,
  ADD CONSTRAINT savings_events_kind_check CHECK (
    kind IN (
      'opening', 'spent', 'withdrawal', 'cancel', 'move', 'deadline_passed'
    )
  );
