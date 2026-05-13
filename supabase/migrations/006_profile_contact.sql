-- =============================================================
-- ScentBox — Public contact email on profile
-- Adds an optional public email users can show on their profile,
-- so other users can reach them without a built-in DM system.
-- =============================================================

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS contact_email TEXT;

-- Light sanity check: text must look like an email if provided.
ALTER TABLE profiles
  DROP CONSTRAINT IF EXISTS profiles_contact_email_format;
ALTER TABLE profiles
  ADD CONSTRAINT profiles_contact_email_format
  CHECK (
    contact_email IS NULL
    OR contact_email ~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
  );
