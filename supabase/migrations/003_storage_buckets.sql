-- =============================================================
-- ScentBox — Storage Buckets
-- Run after 002. Creates public buckets for perfume images,
-- brand logos, list covers, and user avatars, with RLS policies.
-- =============================================================

-- ── Buckets ──────────────────────────────────────────────────────────────────

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  ('perfume-images', 'perfume-images', TRUE,  10485760, ARRAY['image/jpeg','image/png','image/webp']),
  ('brand-logos',    'brand-logos',    TRUE,   5242880, ARRAY['image/jpeg','image/png','image/webp','image/svg+xml']),
  ('list-covers',    'list-covers',    TRUE,   5242880, ARRAY['image/jpeg','image/png','image/webp']),
  ('avatars',        'avatars',        TRUE,   5242880, ARRAY['image/jpeg','image/png','image/webp'])
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- ── Policies — public read, restricted write ─────────────────────────────────

-- Anyone can read images from these public buckets
CREATE POLICY "Public read perfume-images"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'perfume-images');

CREATE POLICY "Public read brand-logos"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'brand-logos');

CREATE POLICY "Public read list-covers"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'list-covers');

CREATE POLICY "Public read avatars"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'avatars');

-- Authenticated users can upload their own avatar
-- Object name convention: '{user_id}/avatar.{ext}'
CREATE POLICY "Users upload own avatar"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'avatars'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users update own avatar"
  ON storage.objects FOR UPDATE
  USING (
    bucket_id = 'avatars'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users delete own avatar"
  ON storage.objects FOR DELETE
  USING (
    bucket_id = 'avatars'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

-- Authenticated users can upload list covers for lists they own
-- Object name convention: '{user_id}/{list_id}.{ext}'
CREATE POLICY "Users upload own list-covers"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'list-covers'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users update own list-covers"
  ON storage.objects FOR UPDATE
  USING (
    bucket_id = 'list-covers'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

-- perfume-images and brand-logos: write access is service-role only
-- (handled by enrichment scripts using SUPABASE_SERVICE_KEY which bypasses RLS).
-- No INSERT/UPDATE/DELETE policies → no anon/authenticated writes possible.
