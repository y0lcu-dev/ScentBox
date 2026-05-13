-- =============================================================
-- ScentBox — Robust handle_new_user trigger
-- Fixes "Database error saving new user" 500 errors caused by:
--   1. Username conflict (email prefix already taken)
--   2. Invalid username characters
--   3. Trigger crashing the whole signup transaction
-- =============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  base_username TEXT;
  final_username TEXT;
  suffix_attempt INT := 0;
BEGIN
  -- Build a base username: meta first, else email prefix, else 'user'.
  base_username := COALESCE(
    NEW.raw_user_meta_data->>'username',
    split_part(NEW.email, '@', 1),
    'user'
  );

  -- Sanitize: lowercase, only [a-z0-9_], collapse runs, trim.
  base_username := lower(base_username);
  base_username := regexp_replace(base_username, '[^a-z0-9_]+', '_', 'g');
  base_username := regexp_replace(base_username, '^_+|_+$', '', 'g');
  IF length(base_username) < 3 THEN
    base_username := 'user_' || substr(NEW.id::text, 1, 8);
  END IF;
  base_username := substr(base_username, 1, 24);

  -- Try base_username, then base_username2 … up to 10 tries.
  final_username := base_username;
  WHILE EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username)
        AND suffix_attempt < 10 LOOP
    suffix_attempt := suffix_attempt + 1;
    final_username := base_username || suffix_attempt::text;
  END LOOP;
  -- Last resort: use 6 chars of the new user's UUID
  IF EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username) THEN
    final_username := base_username || '_' || substr(NEW.id::text, 1, 6);
  END IF;

  BEGIN
    INSERT INTO public.profiles (id, username, display_name)
    VALUES (
      NEW.id,
      final_username,
      COALESCE(
        NEW.raw_user_meta_data->>'full_name',
        NEW.raw_user_meta_data->>'name',
        split_part(NEW.email, '@', 1)
      )
    )
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN
    -- Never let a profile-creation failure break signup.
    -- Profile can be created/repaired later from the client.
    RAISE WARNING 'handle_new_user: profile insert failed for %: %',
      NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

-- Trigger already exists from migration 001; the function replace is enough.
