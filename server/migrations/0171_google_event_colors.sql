-- Preserve individual Google event colors independently of family tags and categories.
ALTER TABLE events ADD COLUMN provider_color TEXT;
ALTER TABLE calendars ADD COLUMN preserve_google_event_colors INTEGER NOT NULL DEFAULT 0;
