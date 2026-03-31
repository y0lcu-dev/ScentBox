-- =============================================================
-- ScentBox — Log Enrichment (Fragrantica-style extra ratings)
-- Run this in Supabase SQL Editor after 001_initial_schema.sql
-- =============================================================

ALTER TABLE logs
  ADD COLUMN IF NOT EXISTS longevity        INTEGER CHECK (longevity BETWEEN 1 AND 5),
  ADD COLUMN IF NOT EXISTS sillage          INTEGER CHECK (sillage BETWEEN 1 AND 5),
  ADD COLUMN IF NOT EXISTS value_for_money  INTEGER CHECK (value_for_money BETWEEN 1 AND 5),
  ADD COLUMN IF NOT EXISTS season           TEXT[],     -- ['spring','summer','fall','winter']
  ADD COLUMN IF NOT EXISTS gender_impression TEXT CHECK (gender_impression IN ('feminine','unisex','masculine'));

-- Index for season queries (GIN on array)
CREATE INDEX IF NOT EXISTS idx_logs_season ON logs USING gin(season);
CREATE INDEX IF NOT EXISTS idx_logs_gender_impression ON logs(gender_impression);
