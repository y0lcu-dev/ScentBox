-- =============================================================
-- ScentBox — Initial Database Schema
-- Run this in Supabase SQL Editor (Project → SQL Editor → New Query)
-- =============================================================

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- =============================================================
-- TABLES
-- =============================================================

-- Brands
CREATE TABLE IF NOT EXISTS brands (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,
  country TEXT,
  description TEXT,
  logo_url TEXT,
  website_url TEXT,
  founded_year INTEGER,
  perfume_count INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_brands_slug ON brands(slug);
CREATE INDEX IF NOT EXISTS idx_brands_name ON brands USING gin(name gin_trgm_ops);

-- Notes (Koku Notaları)
CREATE TABLE IF NOT EXISTS notes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,
  category TEXT, -- citrus, floral, woody, spicy, fruity, green, musk, oriental
  description TEXT,
  image_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notes_category ON notes(category);
CREATE INDEX IF NOT EXISTS idx_notes_name ON notes USING gin(name gin_trgm_ops);

-- Accords (Koku Karakterleri)
CREATE TABLE IF NOT EXISTS accords (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,
  color TEXT, -- hex color code
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Perfumes
CREATE TABLE IF NOT EXISTS perfumes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  brand_id UUID REFERENCES brands(id) ON DELETE CASCADE,

  gender TEXT CHECK (gender IN ('men', 'women', 'unisex')),
  release_year INTEGER,
  concentration TEXT, -- Eau de Parfum, Eau de Toilette, Parfum, Eau de Cologne
  description TEXT,
  perfumer TEXT,

  image_url TEXT,
  thumbnail_url TEXT,

  -- Denormalized stats (updated by triggers)
  avg_rating NUMERIC(3,2) DEFAULT 0,
  rating_count INTEGER DEFAULT 0,
  review_count INTEGER DEFAULT 0,
  log_count INTEGER DEFAULT 0,
  wishlist_count INTEGER DEFAULT 0,

  source_url TEXT,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_perfumes_slug ON perfumes(slug);
CREATE INDEX IF NOT EXISTS idx_perfumes_brand ON perfumes(brand_id);
CREATE INDEX IF NOT EXISTS idx_perfumes_gender ON perfumes(gender);
CREATE INDEX IF NOT EXISTS idx_perfumes_year ON perfumes(release_year);
CREATE INDEX IF NOT EXISTS idx_perfumes_rating ON perfumes(avg_rating DESC);
CREATE INDEX IF NOT EXISTS idx_perfumes_name ON perfumes USING gin(name gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_perfumes_log_count ON perfumes(log_count DESC);

-- Perfume ↔ Note (Koku Piramidi)
CREATE TABLE IF NOT EXISTS perfume_notes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  note_id UUID REFERENCES notes(id) ON DELETE CASCADE,
  layer TEXT NOT NULL CHECK (layer IN ('top', 'middle', 'base')),
  UNIQUE(perfume_id, note_id, layer)
);

CREATE INDEX IF NOT EXISTS idx_perfume_notes_perfume ON perfume_notes(perfume_id);
CREATE INDEX IF NOT EXISTS idx_perfume_notes_note ON perfume_notes(note_id);
CREATE INDEX IF NOT EXISTS idx_perfume_notes_layer ON perfume_notes(layer);

-- Perfume ↔ Accord
CREATE TABLE IF NOT EXISTS perfume_accords (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  accord_id UUID REFERENCES accords(id) ON DELETE CASCADE,
  strength NUMERIC(5,2) DEFAULT 0, -- 0-100
  UNIQUE(perfume_id, accord_id)
);

CREATE INDEX IF NOT EXISTS idx_perfume_accords_perfume ON perfume_accords(perfume_id);

-- Profiles (auto-created on auth.users insert via trigger)
CREATE TABLE IF NOT EXISTS profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT,
  bio TEXT,
  avatar_url TEXT,

  log_count INTEGER DEFAULT 0,
  review_count INTEGER DEFAULT 0,
  list_count INTEGER DEFAULT 0,
  following_count INTEGER DEFAULT 0,
  followers_count INTEGER DEFAULT 0,

  favorite_perfume_id UUID REFERENCES perfumes(id),
  preferred_gender TEXT,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_profiles_username ON profiles(username);

-- Logs (Parfüm Günlüğü)
CREATE TABLE IF NOT EXISTS logs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,

  rating NUMERIC(2,1) CHECK (rating >= 0.5 AND rating <= 5.0),
  review_text TEXT,
  contains_spoilers BOOLEAN DEFAULT FALSE,

  status TEXT NOT NULL CHECK (status IN ('owned', 'tried', 'sampled', 'wishlist')),

  logged_date DATE DEFAULT CURRENT_DATE,
  is_favorite BOOLEAN DEFAULT FALSE,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_logs_user ON logs(user_id);
CREATE INDEX IF NOT EXISTS idx_logs_perfume ON logs(perfume_id);
CREATE INDEX IF NOT EXISTS idx_logs_status ON logs(status);
CREATE INDEX IF NOT EXISTS idx_logs_date ON logs(logged_date DESC);
CREATE INDEX IF NOT EXISTS idx_logs_rating ON logs(rating);
CREATE UNIQUE INDEX IF NOT EXISTS idx_logs_user_perfume ON logs(user_id, perfume_id);

-- Reviews (Detaylı Yorumlar)
CREATE TABLE IF NOT EXISTS reviews (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  log_id UUID REFERENCES logs(id) ON DELETE SET NULL,

  title TEXT,
  body TEXT NOT NULL,
  rating NUMERIC(2,1) CHECK (rating >= 0.5 AND rating <= 5.0),

  longevity_rating INTEGER CHECK (longevity_rating BETWEEN 1 AND 5),
  sillage_rating INTEGER CHECK (sillage_rating BETWEEN 1 AND 5),
  value_rating INTEGER CHECK (value_rating BETWEEN 1 AND 5),

  best_season TEXT[],   -- ['spring', 'summer', 'fall', 'winter']
  best_occasion TEXT[], -- ['casual', 'formal', 'date', 'office', 'sport']

  like_count INTEGER DEFAULT 0,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_reviews_user ON reviews(user_id);
CREATE INDEX IF NOT EXISTS idx_reviews_perfume ON reviews(perfume_id);
CREATE INDEX IF NOT EXISTS idx_reviews_likes ON reviews(like_count DESC);

-- Review Likes
CREATE TABLE IF NOT EXISTS review_likes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  review_id UUID REFERENCES reviews(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, review_id)
);

-- Lists (Kullanıcı Listeleri)
CREATE TABLE IF NOT EXISTS lists (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,

  title TEXT NOT NULL,
  description TEXT,
  slug TEXT NOT NULL,
  is_public BOOLEAN DEFAULT TRUE,
  is_ranked BOOLEAN DEFAULT FALSE,

  cover_image_url TEXT,
  perfume_count INTEGER DEFAULT 0,
  like_count INTEGER DEFAULT 0,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_lists_user ON lists(user_id);
CREATE INDEX IF NOT EXISTS idx_lists_public ON lists(is_public) WHERE is_public = TRUE;

-- List Items
CREATE TABLE IF NOT EXISTS list_items (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  list_id UUID REFERENCES lists(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  position INTEGER DEFAULT 0,
  notes TEXT,
  added_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(list_id, perfume_id)
);

CREATE INDEX IF NOT EXISTS idx_list_items_list ON list_items(list_id);
CREATE INDEX IF NOT EXISTS idx_list_items_position ON list_items(list_id, position);

-- Follows (Takip Sistemi)
CREATE TABLE IF NOT EXISTS follows (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  follower_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  following_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(follower_id, following_id),
  CHECK (follower_id != following_id)
);

CREATE INDEX IF NOT EXISTS idx_follows_follower ON follows(follower_id);
CREATE INDEX IF NOT EXISTS idx_follows_following ON follows(following_id);

-- Activities (Aktivite Feed'i)
CREATE TABLE IF NOT EXISTS activities (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,

  activity_type TEXT NOT NULL CHECK (activity_type IN (
    'log', 'review', 'list_create', 'follow', 'like_review'
  )),

  perfume_id UUID REFERENCES perfumes(id),
  review_id UUID REFERENCES reviews(id),
  list_id UUID REFERENCES lists(id),
  target_user_id UUID REFERENCES auth.users(id),

  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_activities_user ON activities(user_id);
CREATE INDEX IF NOT EXISTS idx_activities_type ON activities(activity_type);
CREATE INDEX IF NOT EXISTS idx_activities_created ON activities(created_at DESC);

-- =============================================================
-- ROW LEVEL SECURITY
-- =============================================================

ALTER TABLE brands ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON brands FOR SELECT USING (true);

ALTER TABLE notes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON notes FOR SELECT USING (true);

ALTER TABLE accords ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON accords FOR SELECT USING (true);

ALTER TABLE perfumes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON perfumes FOR SELECT USING (true);

ALTER TABLE perfume_notes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON perfume_notes FOR SELECT USING (true);

ALTER TABLE perfume_accords ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON perfume_accords FOR SELECT USING (true);

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON profiles FOR SELECT USING (true);
CREATE POLICY "Kendi profilini düzenle" ON profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Kayit sirasinda profil olustur" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);

ALTER TABLE logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON logs FOR SELECT USING (true);
CREATE POLICY "Kendi logunu yaz" ON logs FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi logunu düzenle" ON logs FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi logunu sil" ON logs FOR DELETE USING (auth.uid() = user_id);

ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON reviews FOR SELECT USING (true);
CREATE POLICY "Kendi yorumunu yaz" ON reviews FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi yorumunu düzenle" ON reviews FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi yorumunu sil" ON reviews FOR DELETE USING (auth.uid() = user_id);

ALTER TABLE review_likes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON review_likes FOR SELECT USING (true);
CREATE POLICY "Begeni ekle" ON review_likes FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Begenini sil" ON review_likes FOR DELETE USING (auth.uid() = user_id);

ALTER TABLE lists ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public listeleri oku" ON lists FOR SELECT USING (is_public = true OR auth.uid() = user_id);
CREATE POLICY "Kendi listeni yaz" ON lists FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi listeni düzenle" ON lists FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi listeni sil" ON lists FOR DELETE USING (auth.uid() = user_id);

ALTER TABLE list_items ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Liste sahibi yönetir" ON list_items FOR ALL USING (
  EXISTS (SELECT 1 FROM lists WHERE lists.id = list_id AND lists.user_id = auth.uid())
);
CREATE POLICY "Public listeleri oku" ON list_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM lists WHERE lists.id = list_id AND lists.is_public = true)
);

ALTER TABLE follows ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON follows FOR SELECT USING (true);
CREATE POLICY "Kendi takibini yönet" ON follows FOR INSERT WITH CHECK (auth.uid() = follower_id);
CREATE POLICY "Kendi takibini sil" ON follows FOR DELETE USING (auth.uid() = follower_id);

ALTER TABLE activities ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON activities FOR SELECT USING (true);
CREATE POLICY "Kendi aktiviteni yaz" ON activities FOR INSERT WITH CHECK (auth.uid() = user_id);

-- =============================================================
-- TRIGGERS & FUNCTIONS
-- =============================================================

-- Auto-create profile on sign up
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, username, display_name)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'username', split_part(NEW.email, '@', 1)),
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1))
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Update perfume stats on log change
CREATE OR REPLACE FUNCTION update_perfume_stats()
RETURNS TRIGGER AS $$
DECLARE
  target_perfume_id UUID;
BEGIN
  target_perfume_id := COALESCE(NEW.perfume_id, OLD.perfume_id);
  UPDATE perfumes SET
    avg_rating = COALESCE((SELECT AVG(rating) FROM logs WHERE perfume_id = target_perfume_id AND rating IS NOT NULL), 0),
    rating_count = (SELECT COUNT(*) FROM logs WHERE perfume_id = target_perfume_id AND rating IS NOT NULL),
    log_count = (SELECT COUNT(*) FROM logs WHERE perfume_id = target_perfume_id),
    wishlist_count = (SELECT COUNT(*) FROM logs WHERE perfume_id = target_perfume_id AND status = 'wishlist')
  WHERE id = target_perfume_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_perfume_stats
  AFTER INSERT OR UPDATE OR DELETE ON logs
  FOR EACH ROW EXECUTE FUNCTION update_perfume_stats();

-- Update review_count on perfume when a review is added/deleted
CREATE OR REPLACE FUNCTION update_perfume_review_count()
RETURNS TRIGGER AS $$
DECLARE
  target_perfume_id UUID;
BEGIN
  target_perfume_id := COALESCE(NEW.perfume_id, OLD.perfume_id);
  UPDATE perfumes SET
    review_count = (SELECT COUNT(*) FROM reviews WHERE perfume_id = target_perfume_id)
  WHERE id = target_perfume_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_review_count
  AFTER INSERT OR DELETE ON reviews
  FOR EACH ROW EXECUTE FUNCTION update_perfume_review_count();

-- Update profile stats
CREATE OR REPLACE FUNCTION update_profile_stats()
RETURNS TRIGGER AS $$
DECLARE
  target_user_id UUID;
BEGIN
  target_user_id := COALESCE(NEW.user_id, OLD.user_id);
  UPDATE profiles SET
    log_count = (SELECT COUNT(*) FROM logs WHERE user_id = target_user_id),
    review_count = (SELECT COUNT(*) FROM reviews WHERE user_id = target_user_id)
  WHERE id = target_user_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_profile_on_log
  AFTER INSERT OR UPDATE OR DELETE ON logs
  FOR EACH ROW EXECUTE FUNCTION update_profile_stats();

CREATE OR REPLACE TRIGGER trigger_update_profile_on_review
  AFTER INSERT OR DELETE ON reviews
  FOR EACH ROW EXECUTE FUNCTION update_profile_stats();

-- Update follow counts
CREATE OR REPLACE FUNCTION update_follow_counts()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE profiles SET following_count = following_count + 1 WHERE id = NEW.follower_id;
    UPDATE profiles SET followers_count = followers_count + 1 WHERE id = NEW.following_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE profiles SET following_count = GREATEST(following_count - 1, 0) WHERE id = OLD.follower_id;
    UPDATE profiles SET followers_count = GREATEST(followers_count - 1, 0) WHERE id = OLD.following_id;
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_follow_counts
  AFTER INSERT OR DELETE ON follows
  FOR EACH ROW EXECUTE FUNCTION update_follow_counts();

-- Update review like count
CREATE OR REPLACE FUNCTION update_review_like_count()
RETURNS TRIGGER AS $$
DECLARE
  target_review_id UUID;
BEGIN
  target_review_id := COALESCE(NEW.review_id, OLD.review_id);
  UPDATE reviews SET
    like_count = (SELECT COUNT(*) FROM review_likes WHERE review_id = target_review_id)
  WHERE id = target_review_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_review_like_count
  AFTER INSERT OR DELETE ON review_likes
  FOR EACH ROW EXECUTE FUNCTION update_review_like_count();

-- Update list perfume count
CREATE OR REPLACE FUNCTION update_list_count()
RETURNS TRIGGER AS $$
DECLARE
  target_list_id UUID;
BEGIN
  target_list_id := COALESCE(NEW.list_id, OLD.list_id);
  UPDATE lists SET
    perfume_count = (SELECT COUNT(*) FROM list_items WHERE list_id = target_list_id)
  WHERE id = target_list_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_list_count
  AFTER INSERT OR DELETE ON list_items
  FOR EACH ROW EXECUTE FUNCTION update_list_count();

-- Update brand perfume count
CREATE OR REPLACE FUNCTION update_brand_perfume_count()
RETURNS TRIGGER AS $$
DECLARE
  target_brand_id UUID;
BEGIN
  target_brand_id := COALESCE(NEW.brand_id, OLD.brand_id);
  UPDATE brands SET
    perfume_count = (SELECT COUNT(*) FROM perfumes WHERE brand_id = target_brand_id)
  WHERE id = target_brand_id;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_brand_perfume_count
  AFTER INSERT OR DELETE ON perfumes
  FOR EACH ROW EXECUTE FUNCTION update_brand_perfume_count();

-- =============================================================
-- Done! Run the seed script next to populate data.
-- =============================================================
