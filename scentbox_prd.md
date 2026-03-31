# Scentbox — Product Requirements Document (PRD)
# "Letterboxd for Perfumes"

> **Bu doküman bir yapay zeka kodlama asistanına (Claude, Cursor, Copilot vb.) verilmek üzere hazırlanmıştır.**
> Tüm ekranlar, veritabanı şeması, API endpoint'leri ve iş mantığı detaylı şekilde tanımlanmıştır.

---

## 1. Proje Özeti

**Scentbox**, parfüm tutkunları için sosyal bir platform. Kullanıcılar parfümleri keşfeder, koleksiyonlarına ekler, puanlar, yorum yazar ve diğer kullanıcıları takip eder. Letterboxd'un filmler için yaptığını, Scentbox parfümler için yapıyor.

### 1.1 Hedef Kitle
- Parfüm meraklıları (18-45 yaş)
- Parfüm koleksiyoncuları
- Parfüm e-ticaret siteleri (ileride API entegrasyonu)
- Parfüm blog/içerik üreticileri

### 1.2 Temel Değer Önerisi
- Fragrantica'nın bilgi derinliği + Letterboxd'un sosyal deneyimi + modern, temiz UI
- Fragrantica'nın mobil uygulaması PWA ve kötü UX — Scentbox native Flutter ile fark yaratacak
- Koleksiyon takibi, wish list, günlük (diary) özelliği — Fragrantica'da yok
- AI destekli kişisel parfüm önerileri

### 1.3 Tech Stack
| Katman | Teknoloji | Neden |
|--------|-----------|-------|
| Frontend | Flutter (iOS + Android) | Tek codebase, native performans |
| Backend | Supabase | Auth, PostgreSQL, Storage, Edge Functions, Realtime |
| Veritabanı | Supabase PostgreSQL | RLS, realtime subscriptions, full-text search |
| Auth | Supabase Auth | Email, Google, Apple sign-in |
| Storage | Supabase Storage | Profil fotoğrafları |
| AI | Supabase Edge Functions + OpenAI/Claude API | Parfüm önerileri |
| State Management | Riverpod veya Bloc | Flutter state yönetimi |
| Navigasyon | GoRouter | Deklaratif routing |

---

## 2. Veritabanı Şeması (Supabase PostgreSQL)

### 2.1 Tablo: `brands` (Markalar)
```sql
CREATE TABLE brands (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,          -- URL-friendly: "christian-dior"
  country TEXT,                        -- "France"
  description TEXT,
  logo_url TEXT,
  website_url TEXT,
  founded_year INTEGER,
  perfume_count INTEGER DEFAULT 0,    -- denormalized, trigger ile güncellenir
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_brands_slug ON brands(slug);
CREATE INDEX idx_brands_name ON brands USING gin(name gin_trgm_ops);  -- fuzzy search
```

### 2.2 Tablo: `notes` (Koku Notaları)
```sql
CREATE TABLE notes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,
  category TEXT,                       -- "citrus", "floral", "woody", "spicy", "fruity", "green", "musk", "oriental"
  description TEXT,
  image_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notes_category ON notes(category);
CREATE INDEX idx_notes_name ON notes USING gin(name gin_trgm_ops);
```

### 2.3 Tablo: `accords` (Koku Karakterleri)
```sql
CREATE TABLE accords (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,           -- "woody", "fresh spicy", "aromatic"
  slug TEXT NOT NULL UNIQUE,
  color TEXT,                          -- hex renk kodu (UI'da bar rengi için)
  created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### 2.4 Tablo: `perfumes` (Parfümler)
```sql
CREATE TABLE perfumes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,           -- "dior-sauvage-eau-de-parfum"
  brand_id UUID REFERENCES brands(id) ON DELETE CASCADE,
  
  -- Temel Bilgiler
  gender TEXT CHECK (gender IN ('men', 'women', 'unisex')),
  release_year INTEGER,
  concentration TEXT,                  -- "Eau de Parfum", "Eau de Toilette", "Parfum", "Eau de Cologne"
  description TEXT,
  perfumer TEXT,                       -- parfümör adı
  
  -- Görseller
  image_url TEXT,
  thumbnail_url TEXT,
  
  -- İstatistikler (denormalized — trigger ile güncellenir)
  avg_rating NUMERIC(3,2) DEFAULT 0,  -- 0.00 - 5.00
  rating_count INTEGER DEFAULT 0,
  review_count INTEGER DEFAULT 0,
  log_count INTEGER DEFAULT 0,        -- kaç kişi logladı
  wishlist_count INTEGER DEFAULT 0,
  
  -- Kaynak
  source_url TEXT,                     -- orijinal veri kaynağı URL'si
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_perfumes_slug ON perfumes(slug);
CREATE INDEX idx_perfumes_brand ON perfumes(brand_id);
CREATE INDEX idx_perfumes_gender ON perfumes(gender);
CREATE INDEX idx_perfumes_year ON perfumes(release_year);
CREATE INDEX idx_perfumes_rating ON perfumes(avg_rating DESC);
CREATE INDEX idx_perfumes_name ON perfumes USING gin(name gin_trgm_ops);  -- fuzzy search
CREATE INDEX idx_perfumes_log_count ON perfumes(log_count DESC);
```

### 2.5 Tablo: `perfume_notes` (Parfüm ↔ Nota İlişkisi)
```sql
CREATE TABLE perfume_notes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  note_id UUID REFERENCES notes(id) ON DELETE CASCADE,
  layer TEXT NOT NULL CHECK (layer IN ('top', 'middle', 'base')),
  
  UNIQUE(perfume_id, note_id, layer)
);

CREATE INDEX idx_perfume_notes_perfume ON perfume_notes(perfume_id);
CREATE INDEX idx_perfume_notes_note ON perfume_notes(note_id);
CREATE INDEX idx_perfume_notes_layer ON perfume_notes(layer);
```

### 2.6 Tablo: `perfume_accords` (Parfüm ↔ Accord İlişkisi)
```sql
CREATE TABLE perfume_accords (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  accord_id UUID REFERENCES accords(id) ON DELETE CASCADE,
  strength NUMERIC(5,2) DEFAULT 0,    -- 0-100 arası güç yüzdesi
  
  UNIQUE(perfume_id, accord_id)
);

CREATE INDEX idx_perfume_accords_perfume ON perfume_accords(perfume_id);
```

### 2.7 Tablo: `profiles` (Kullanıcı Profilleri)
```sql
CREATE TABLE profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT,
  bio TEXT,
  avatar_url TEXT,
  
  -- İstatistikler (denormalized)
  log_count INTEGER DEFAULT 0,
  review_count INTEGER DEFAULT 0,
  list_count INTEGER DEFAULT 0,
  following_count INTEGER DEFAULT 0,
  followers_count INTEGER DEFAULT 0,
  
  -- Tercihler
  favorite_perfume_id UUID REFERENCES perfumes(id),
  preferred_gender TEXT,               -- tercih ettiği cinsiyet filtresi
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_profiles_username ON profiles(username);
```

### 2.8 Tablo: `logs` (Parfüm Günlüğü — Letterboxd'daki diary)
```sql
CREATE TABLE logs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  
  -- Puanlama
  rating NUMERIC(2,1) CHECK (rating >= 0.5 AND rating <= 5.0),  -- 0.5 artışlarla: 0.5, 1.0, 1.5 ... 5.0
  
  -- Yorum (opsiyonel)
  review_text TEXT,
  contains_spoilers BOOLEAN DEFAULT FALSE,
  
  -- Durum
  status TEXT NOT NULL CHECK (status IN ('owned', 'tried', 'sampled', 'wishlist')),
  
  -- Metadata
  logged_date DATE DEFAULT CURRENT_DATE,  -- kullanıcının parfümü denediği tarih
  is_favorite BOOLEAN DEFAULT FALSE,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_logs_user ON logs(user_id);
CREATE INDEX idx_logs_perfume ON logs(perfume_id);
CREATE INDEX idx_logs_status ON logs(status);
CREATE INDEX idx_logs_date ON logs(logged_date DESC);
CREATE INDEX idx_logs_rating ON logs(rating);
CREATE UNIQUE INDEX idx_logs_user_perfume ON logs(user_id, perfume_id);  -- bir parfüm bir kez loglanır
```

### 2.9 Tablo: `reviews` (Detaylı Yorumlar)
```sql
CREATE TABLE reviews (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  log_id UUID REFERENCES logs(id) ON DELETE CASCADE,
  
  title TEXT,
  body TEXT NOT NULL,
  rating NUMERIC(2,1) CHECK (rating >= 0.5 AND rating <= 5.0),
  
  -- Detaylı Puanlama (opsiyonel)
  longevity_rating INTEGER CHECK (longevity_rating BETWEEN 1 AND 5),
  sillage_rating INTEGER CHECK (sillage_rating BETWEEN 1 AND 5),
  value_rating INTEGER CHECK (value_rating BETWEEN 1 AND 5),
  
  -- Mevsim Önerileri
  best_season TEXT[],                  -- ['spring', 'summer', 'fall', 'winter']
  best_occasion TEXT[],               -- ['casual', 'formal', 'date', 'office', 'sport']
  
  -- Etkileşim
  like_count INTEGER DEFAULT 0,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_reviews_user ON reviews(user_id);
CREATE INDEX idx_reviews_perfume ON reviews(perfume_id);
CREATE INDEX idx_reviews_likes ON reviews(like_count DESC);
```

### 2.10 Tablo: `review_likes` (Yorum Beğenileri)
```sql
CREATE TABLE review_likes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  review_id UUID REFERENCES reviews(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(user_id, review_id)
);
```

### 2.11 Tablo: `lists` (Kullanıcı Listeleri)
```sql
CREATE TABLE lists (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  
  title TEXT NOT NULL,                 -- "Yaz Parfümlerim", "En İyi Oud'lar"
  description TEXT,
  slug TEXT NOT NULL,
  is_public BOOLEAN DEFAULT TRUE,
  is_ranked BOOLEAN DEFAULT FALSE,    -- sıralı liste mi?
  
  -- Kapak görseli (ilk 4 parfümden otomatik veya custom)
  cover_image_url TEXT,
  
  -- İstatistikler
  perfume_count INTEGER DEFAULT 0,
  like_count INTEGER DEFAULT 0,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_lists_user ON lists(user_id);
CREATE INDEX idx_lists_public ON lists(is_public) WHERE is_public = TRUE;
```

### 2.12 Tablo: `list_items` (Liste İçeriği)
```sql
CREATE TABLE list_items (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  list_id UUID REFERENCES lists(id) ON DELETE CASCADE,
  perfume_id UUID REFERENCES perfumes(id) ON DELETE CASCADE,
  position INTEGER DEFAULT 0,          -- sıralama (ranked listeler için)
  notes TEXT,                          -- kullanıcının listeye özel notu
  
  added_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(list_id, perfume_id)
);

CREATE INDEX idx_list_items_list ON list_items(list_id);
CREATE INDEX idx_list_items_position ON list_items(list_id, position);
```

### 2.13 Tablo: `follows` (Takip Sistemi)
```sql
CREATE TABLE follows (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  follower_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  following_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(follower_id, following_id),
  CHECK (follower_id != following_id)  -- kendini takip edemez
);

CREATE INDEX idx_follows_follower ON follows(follower_id);
CREATE INDEX idx_follows_following ON follows(following_id);
```

### 2.14 Tablo: `activities` (Aktivite Feed'i)
```sql
CREATE TABLE activities (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  
  activity_type TEXT NOT NULL CHECK (activity_type IN (
    'log', 'review', 'list_create', 'follow', 'like_review'
  )),
  
  -- Polimorfik referans
  perfume_id UUID REFERENCES perfumes(id),
  review_id UUID REFERENCES reviews(id),
  list_id UUID REFERENCES lists(id),
  target_user_id UUID REFERENCES auth.users(id),  -- follow durumunda
  
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_activities_user ON activities(user_id);
CREATE INDEX idx_activities_type ON activities(activity_type);
CREATE INDEX idx_activities_created ON activities(created_at DESC);
```

### 2.15 Row Level Security (RLS) Politikaları
```sql
-- Herkes parfümleri, markaları, notaları okuyabilir
ALTER TABLE perfumes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON perfumes FOR SELECT USING (true);

ALTER TABLE brands ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON brands FOR SELECT USING (true);

ALTER TABLE notes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON notes FOR SELECT USING (true);

-- Profiller: herkes okur, sadece kendi profilini düzenler
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON profiles FOR SELECT USING (true);
CREATE POLICY "Kendi profilini düzenle" ON profiles FOR UPDATE USING (auth.uid() = id);

-- Loglar: herkes okur, sadece kendi logunu yazar/düzenler/siler
ALTER TABLE logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON logs FOR SELECT USING (true);
CREATE POLICY "Kendi logunu yaz" ON logs FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi logunu düzenle" ON logs FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi logunu sil" ON logs FOR DELETE USING (auth.uid() = user_id);

-- Yorumlar: herkes okur, kendi yorumunu yönetir
ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON reviews FOR SELECT USING (true);
CREATE POLICY "Kendi yorumunu yaz" ON reviews FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi yorumunu düzenle" ON reviews FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi yorumunu sil" ON reviews FOR DELETE USING (auth.uid() = user_id);

-- Listeler: public olanları herkes okur, kendi listesini yönetir
ALTER TABLE lists ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public listeleri oku" ON lists FOR SELECT USING (is_public = true OR auth.uid() = user_id);
CREATE POLICY "Kendi listeni yaz" ON lists FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Kendi listeni düzenle" ON lists FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Kendi listeni sil" ON lists FOR DELETE USING (auth.uid() = user_id);

-- Takipler
ALTER TABLE follows ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Herkes okuyabilir" ON follows FOR SELECT USING (true);
CREATE POLICY "Kendi takibini yönet" ON follows FOR INSERT WITH CHECK (auth.uid() = follower_id);
CREATE POLICY "Kendi takibini sil" ON follows FOR DELETE USING (auth.uid() = follower_id);
```

### 2.16 Trigger'lar (Denormalized Sayaçlar)
```sql
-- Parfüm loglandığında avg_rating ve log_count güncelle
CREATE OR REPLACE FUNCTION update_perfume_stats()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE perfumes SET
    avg_rating = (SELECT COALESCE(AVG(rating), 0) FROM logs WHERE perfume_id = NEW.perfume_id AND rating IS NOT NULL),
    rating_count = (SELECT COUNT(*) FROM logs WHERE perfume_id = NEW.perfume_id AND rating IS NOT NULL),
    log_count = (SELECT COUNT(*) FROM logs WHERE perfume_id = NEW.perfume_id),
    review_count = (SELECT COUNT(*) FROM reviews WHERE perfume_id = NEW.perfume_id)
  WHERE id = NEW.perfume_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_perfume_stats
AFTER INSERT OR UPDATE OR DELETE ON logs
FOR EACH ROW EXECUTE FUNCTION update_perfume_stats();

-- Profil istatistiklerini güncelle
CREATE OR REPLACE FUNCTION update_profile_stats()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE profiles SET
    log_count = (SELECT COUNT(*) FROM logs WHERE user_id = COALESCE(NEW.user_id, OLD.user_id)),
    review_count = (SELECT COUNT(*) FROM reviews WHERE user_id = COALESCE(NEW.user_id, OLD.user_id))
  WHERE id = COALESCE(NEW.user_id, OLD.user_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_profile_on_log
AFTER INSERT OR UPDATE OR DELETE ON logs
FOR EACH ROW EXECUTE FUNCTION update_profile_stats();

-- Takipçi sayılarını güncelle
CREATE OR REPLACE FUNCTION update_follow_counts()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE profiles SET following_count = following_count + 1 WHERE id = NEW.follower_id;
    UPDATE profiles SET followers_count = followers_count + 1 WHERE id = NEW.following_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE profiles SET following_count = following_count - 1 WHERE id = OLD.follower_id;
    UPDATE profiles SET followers_count = followers_count - 1 WHERE id = OLD.following_id;
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_follow_counts
AFTER INSERT OR DELETE ON follows
FOR EACH ROW EXECUTE FUNCTION update_follow_counts();
```

---

## 3. Ekran Tasarımları & Kullanıcı Akışları

### 3.1 Onboarding & Auth Akışı

#### Ekran: Splash Screen
- Uygulama logosu + "Scentbox" yazısı
- 2 saniye sonra otomatik geçiş

#### Ekran: Welcome Screen
- Kısa tanıtım (3 slide):
  1. "Parfümlerini keşfet ve logla"
  2. "Koleksiyonunu oluştur"  
  3. "Parfüm severlerle bağlan"
- Alt kısımda 2 buton: "Giriş Yap" / "Kayıt Ol"
- "Misafir olarak göz at" linki

#### Ekran: Sign Up
- Email + şifre formu
- VEYA Google ile giriş butonu
- VEYA Apple ile giriş butonu
- Kayıt sonrası → Username seçme ekranı → Profil fotoğrafı (opsiyonel) → Ana sayfa

#### Ekran: Sign In
- Email + şifre formu
- "Şifremi unuttum" linki
- Sosyal giriş butonları

### 3.2 Ana Navigasyon (Bottom Tab Bar)

5 sekme:
1. **Ana Sayfa (Home)** — keşfet feed'i
2. **Arama (Search)** — parfüm/marka/kullanıcı arama
3. **Log (+)** — parfüm logla (orta buton, vurgulu)
4. **Aktivite (Activity)** — bildirimler ve feed
5. **Profil (Profile)** — kendi profilin

### 3.3 Ana Sayfa (Home) Ekranı

#### Bölüm: Popüler Bu Hafta
- Yatay kaydırılabilir parfüm kartları
- Her kart: parfüm görseli, isim, marka, ortalama rating (yıldız)
- Sorgu: `SELECT * FROM perfumes ORDER BY log_count DESC LIMIT 20` (son 7 gün filtreli)

#### Bölüm: Yeni Eklenenler
- Yatay kaydırılabilir parfüm kartları
- Sorgu: `SELECT * FROM perfumes ORDER BY created_at DESC LIMIT 20`

#### Bölüm: Takip Ettiklerinin Son Logları (giriş yapılmışsa)
- Dikey liste, her satırda:
  - Kullanıcı avatarı + ismi
  - Parfüm görseli + ismi + marka
  - Rating (yıldızlar)
  - Log tarihi
  - Kısa yorum snippet (varsa)
- Sorgu:
```sql
SELECT l.*, p.name as perfume_name, p.image_url, p.slug as perfume_slug,
       b.name as brand_name, pr.username, pr.avatar_url
FROM logs l
JOIN perfumes p ON l.perfume_id = p.id
JOIN brands b ON p.brand_id = b.id
JOIN profiles pr ON l.user_id = pr.id
WHERE l.user_id IN (SELECT following_id FROM follows WHERE follower_id = $current_user_id)
ORDER BY l.created_at DESC
LIMIT 30
```

#### Bölüm: Popüler Listeler
- Yatay kaydırılabilir liste kartları
- Her kart: liste başlığı, oluşturan kişi, parfüm sayısı, kapak görseli (ilk 4 parfüm grid)

### 3.4 Parfüm Detay Ekranı

Bu en önemli ekran. Navigasyon: Home → parfüm kartına tıkla → Bu ekran.

#### Hero Section
- Büyük parfüm görseli (üstte)
- Parfüm adı (bold, büyük font)
- Marka adı (tıklanabilir → marka sayfasına git)
- Cinsiyet ikonu + Konsantrasyon (EDP/EDT) + Çıkış yılı
- Ortalama rating: büyük yıldızlar + sayısal değer + "1.2K değerlendirme"

#### Action Buttons (görselin altında, yatay sıralı)
- ⭐ **Puanla** — tıklayınca yarım yıldız seçici açılır
- 👁️ **Logla** — tıklayınca log sheet açılır (status seçimi: owned/tried/sampled/wishlist)
- 📝 **Yorum Yaz** — yorum yazma sayfasına git
- 📋 **Listeye Ekle** — mevcut listeler sheet'i açılır
- ❤️ **Favori** — toggle

#### Koku Piramidi Bölümü
Görsel olarak çekici bir piramit tasarımı:
```
        ╱ Üst Notalar ╲          (en üstte, küçük alan)
       ╱  Bergamot, Biber ╲
      ╱ Orta Notalar       ╲     (ortada, orta alan)  
     ╱  Lavanta, Biber       ╲
    ╱ Alt Notalar              ╲  (en altta, geniş alan)
   ╱  Ambroxan, Sedir, Vanilya  ╲
```
- Her nota tıklanabilir → nota detay sayfasına git
- Notalar chip/tag şeklinde gösterilir

#### Main Accords Bölümü
- Yatay çubuk grafik
- Her accord: renkli çubuk + isim + yüzde
- Örnek:
  - ████████████ Odunsu 85%
  - ██████████ Aromatik 72%
  - ████████ Taze Baharatlı 60%

#### Açıklama Bölümü
- Parfüm açıklaması (genişletilebilir metin, 3 satır sonra "devamını oku")
- Parfümör bilgisi (tıklanabilir)

#### Yorumlar Bölümü
- "Yorumlar (234)" başlığı + "Tümünü Gör" butonu
- Son 3 popüler yorum preview'u
- Her yorum kartı:
  - Kullanıcı avatarı + username + rating
  - Yorum metni (kısaltılmış)
  - Beğeni sayısı + beğen butonu
  - Tarih

#### İstatistikler Bölümü
- Loglayanlar: 1.2K
- Koleksiyonda: 856
- Wish list'te: 2.3K
- Ortalama puan: 4.3/5

#### Benzer Parfümler Bölümü
- Yatay kaydırılabilir parfüm kartları
- Benzerlik algoritması: aynı nota ve accord'ları paylaşan parfümler
- Sorgu (basitleştirilmiş Jaccard):
```sql
WITH target_notes AS (
  SELECT note_id FROM perfume_notes WHERE perfume_id = $perfume_id
),
similar AS (
  SELECT pn.perfume_id,
         COUNT(DISTINCT pn.note_id) as shared_notes,
         COUNT(DISTINCT pn.note_id)::float / 
           (SELECT COUNT(*) FROM target_notes) as similarity
  FROM perfume_notes pn
  WHERE pn.note_id IN (SELECT note_id FROM target_notes)
    AND pn.perfume_id != $perfume_id
  GROUP BY pn.perfume_id
  ORDER BY similarity DESC
  LIMIT 10
)
SELECT p.*, s.similarity
FROM similar s
JOIN perfumes p ON s.perfume_id = p.id
```

### 3.5 Arama Ekranı

#### Üst Kısım
- Arama çubuğu (auto-focus)
- Altında filtre chip'leri: "Parfümler" / "Markalar" / "Notalar" / "Kullanıcılar"

#### Arama Sonuçları
- **Parfümler**: görsel + isim + marka + rating
- **Markalar**: logo + isim + ülke + parfüm sayısı
- **Notalar**: ikon + isim + kategori
- **Kullanıcılar**: avatar + username + display name + log sayısı

#### Arama Yapılmadan Önce
- "Popüler Aramalar" listesi
- "Keşfet" kategorileri: cinsiyet (erkek/kadın/unisex), koku ailesi (odunsu/çiçeksi/oryantal/taze), mevsim

#### Gelişmiş Filtreler (parfüm aramasında)
- Marka (multi-select)
- Cinsiyet (men/women/unisex)
- Konsantrasyon (EDP/EDT/Parfum/EDC)
- Yıl aralığı (slider: 1920-2026)
- Rating aralığı (slider: 0-5)
- Nota bazlı filtre: "Bu notayı içeren parfümler" (multi-select)

### 3.6 Log Ekranı (+ butonu)

Bottom sheet olarak açılır:

#### Adım 1: Parfüm Seç
- Arama çubuğu ile parfüm ara
- Son loglanan parfümler listesi (hızlı erişim)

#### Adım 2: Log Detayları
- **Status seçimi** (zorunlu): 4 seçenek butonları
  - 🧴 Koleksiyonumda (owned)
  - 👃 Denedim (tried)
  - 💧 Sample/Decant (sampled)
  - 💝 İstek Listem (wishlist)
- **Rating** (opsiyonel): 0.5 artışlı yıldız seçici (tıkla veya kaydır)
- **Tarih** (opsiyonel): tarih seçici (default: bugün)
- **Favori mi?**: kalp toggle
- **Yorum** (opsiyonel): metin alanı
- **Kaydet** butonu

### 3.7 Yorum Yazma Ekranı

Tam sayfa ekran:
- Üstte parfüm mini kartı (görsel + isim + marka)
- **Genel Rating**: yıldız seçici (0.5-5.0)
- **Detaylı Puanlama** (opsiyonel, genişletilebilir):
  - Kalıcılık (Longevity): 1-5
  - Yayılım (Sillage): 1-5
  - Fiyat/Performans: 1-5
- **Mevsim Önerisi** (opsiyonel): ilkbahar/yaz/sonbahar/kış chip'leri (multi-select)
- **Ortam Önerisi** (opsiyonel): günlük/resmi/romantik/ofis/spor chip'leri (multi-select)
- **Başlık** (opsiyonel): text input
- **Yorum Metni** (zorunlu): büyük text area (min 50 karakter)
- **Paylaş** butonu

### 3.8 Profil Ekranı

#### Profil Header
- Avatar (büyük, yuvarlak)
- Display name + @username
- Bio (varsa)
- İstatistik satırı: "123 log · 45 yorum · 12 liste"
- Takipçi satırı: "234 takipçi · 156 takip" (tıklanabilir)
- **Profili Düzenle** butonu (kendi profilinde)
- **Takip Et** / **Takipten Çık** butonu (başkasının profilinde)

#### Profil Sekmeleri (tab bar)
1. **Loglar**: kronolojik parfüm günlüğü (grid veya liste görünümü)
2. **Yorumlar**: kullanıcının yazdığı yorumlar
3. **Listeler**: oluşturduğu listeler
4. **İstatistikler**: koku profili analizi

#### İstatistikler Sekmesi
- "En Çok Sevdiğin Notalar" (bar chart): logladığı parfümlerdeki en sık notalar
- "Koku Profili" (radar/spider chart): odunsu, çiçeksi, oryantal, taze, meyvemsi, baharatlı
- "Marka Dağılımı" (pie chart): en çok logladığı markalar
- "Yıllara Göre Loglar" (line chart): aylık log sayısı

### 3.9 Marka Detay Ekranı

- Marka logosu + isim + ülke + kuruluş yılı
- Açıklama
- "Parfümleri (234)" — grid görünüm
- Filtreleme: cinsiyet, konsantrasyon, yıl, rating
- Sıralama: popülerlik, rating, yeni eklenenler, yıl

### 3.10 Nota Detay Ekranı

- Nota görseli + isim + kategori
- Açıklama
- "Bu notayı içeren parfümler (1.2K)" — grid görünüm
- "Üst nota olarak: 450 parfüm"
- "Orta nota olarak: 380 parfüm"
- "Alt nota olarak: 370 parfüm"

### 3.11 Aktivite/Bildirim Ekranı

2 sekme:
1. **Feed**: takip ettiklerinin aktiviteleri
   - "Ahmet, Dior Sauvage'ı 4.5 puan verdi"
   - "Zeynep, 'Sonbahar Parfümleri' listesi oluşturdu"
   - "Mehmet seni takip etmeye başladı"
2. **Bildirimler**: sana özel
   - "Yorumun 10 beğeni aldı!"
   - "Ali senin yorumunu beğendi"
   - "Yeni takipçin: @parfumsever"

### 3.12 Liste Detay Ekranı

- Liste başlığı + açıklama
- Oluşturan kullanıcı kartı
- Parfüm sayısı + beğeni sayısı
- Beğen butonu
- Parfüm listesi (sıralı veya sırasız):
  - Her satır: sıra no (ranked ise) + parfüm görseli + isim + marka + kullanıcı notu (varsa)

---

## 4. Veri Seed (Başlangıç Verisi)

### 4.1 Veri Kaynağı
Parfumo dataset (açık kaynak, 59.325 parfüm) kullanılacak:
- Kaynak: https://github.com/rfordatascience/tidytuesday/blob/main/data/2024/2024-12-10/
- Dosya: `parfumo_data_clean.csv`
- Alanlar: Name, Brand, Year, Concentration, Rating, Rating_Count, Main_Accords, Top_Notes, Middle_Notes, Base_Notes, Perfumer, URL

### 4.2 Veri İşleme Pipeline
1. CSV indir
2. Python script ile temizle:
   - Marka isimlerini normalize et
   - Notaları ayır (virgülle ayrılmış string → array)
   - Slug'ları oluştur
   - Eksik verileri işaretle
3. Supabase'e yükle (brands → notes → accords → perfumes → perfume_notes → perfume_accords sırasıyla)

### 4.3 Görsel Kaynağı
- Parfüm görselleri için: başlangıçta placeholder kullan
- İleride: kullanıcıların yüklediği görseller veya açık kaynak görsel API'leri

---

## 5. Edge Functions (Supabase Serverless)

### 5.1 Benzer Parfüm Önerisi
```
POST /functions/v1/similar-perfumes
Body: { "perfume_id": "uuid" }
Response: { "similar": [{ "perfume": {...}, "similarity_score": 0.85 }] }
```
Jaccard benzerlik algoritması: ortak nota sayısı / toplam nota sayısı. Aynı koku ailesine bonus +0.15.

### 5.2 Koku Profili Analizi
```
POST /functions/v1/scent-profile
Body: { "user_id": "uuid" }
Response: { 
  "top_notes": [{"name": "bergamot", "count": 12}],
  "top_accords": [{"name": "woody", "avg_strength": 78}],
  "favorite_brands": [{"name": "Dior", "count": 5}],
  "gender_distribution": {"men": 60, "women": 20, "unisex": 20}
}
```

### 5.3 AI Parfüm Önerisi (İleri Seviye)
```
POST /functions/v1/ai-recommend
Body: { "user_id": "uuid", "mood": "romantic evening" }
Response: { "recommendations": [...], "explanation": "..." }
```
Kullanıcının log geçmişi + mood/ortam parametresi → OpenAI/Claude API ile kişisel öneri.

---

## 6. Flutter Proje Yapısı

```
lib/
├── main.dart
├── app.dart                          # MaterialApp, tema, router
│
├── core/
│   ├── constants/
│   │   ├── app_colors.dart
│   │   ├── app_text_styles.dart
│   │   └── app_constants.dart
│   ├── theme/
│   │   └── app_theme.dart
│   ├── router/
│   │   └── app_router.dart           # GoRouter yapılandırması
│   ├── services/
│   │   ├── supabase_service.dart     # Supabase client singleton
│   │   └── auth_service.dart
│   └── utils/
│       ├── slug_utils.dart
│       └── date_utils.dart
│
├── features/
│   ├── auth/
│   │   ├── screens/
│   │   │   ├── welcome_screen.dart
│   │   │   ├── sign_in_screen.dart
│   │   │   └── sign_up_screen.dart
│   │   ├── providers/               # veya bloc/
│   │   │   └── auth_provider.dart
│   │   └── widgets/
│   │       └── social_sign_in_button.dart
│   │
│   ├── home/
│   │   ├── screens/
│   │   │   └── home_screen.dart
│   │   ├── providers/
│   │   │   └── home_provider.dart
│   │   └── widgets/
│   │       ├── perfume_card.dart
│   │       ├── popular_section.dart
│   │       ├── feed_item.dart
│   │       └── list_preview_card.dart
│   │
│   ├── perfume_detail/
│   │   ├── screens/
│   │   │   └── perfume_detail_screen.dart
│   │   ├── providers/
│   │   │   └── perfume_detail_provider.dart
│   │   └── widgets/
│   │       ├── scent_pyramid.dart
│   │       ├── accord_bars.dart
│   │       ├── review_card.dart
│   │       ├── similar_perfumes.dart
│   │       ├── rating_selector.dart
│   │       └── log_bottom_sheet.dart
│   │
│   ├── search/
│   │   ├── screens/
│   │   │   ├── search_screen.dart
│   │   │   └── filter_screen.dart
│   │   ├── providers/
│   │   │   └── search_provider.dart
│   │   └── widgets/
│   │       ├── search_result_item.dart
│   │       └── filter_chips.dart
│   │
│   ├── log/
│   │   ├── screens/
│   │   │   └── log_screen.dart
│   │   └── widgets/
│   │       ├── status_selector.dart
│   │       └── star_rating.dart
│   │
│   ├── review/
│   │   ├── screens/
│   │   │   ├── write_review_screen.dart
│   │   │   └── review_detail_screen.dart
│   │   └── widgets/
│   │       ├── detailed_rating.dart
│   │       └── season_chips.dart
│   │
│   ├── profile/
│   │   ├── screens/
│   │   │   ├── profile_screen.dart
│   │   │   ├── edit_profile_screen.dart
│   │   │   └── followers_screen.dart
│   │   ├── providers/
│   │   │   └── profile_provider.dart
│   │   └── widgets/
│   │       ├── profile_header.dart
│   │       ├── log_grid.dart
│   │       ├── scent_profile_chart.dart
│   │       └── stats_section.dart
│   │
│   ├── lists/
│   │   ├── screens/
│   │   │   ├── create_list_screen.dart
│   │   │   └── list_detail_screen.dart
│   │   └── widgets/
│   │       └── list_item_card.dart
│   │
│   ├── activity/
│   │   ├── screens/
│   │   │   └── activity_screen.dart
│   │   └── widgets/
│   │       ├── activity_item.dart
│   │       └── notification_item.dart
│   │
│   ├── brand/
│   │   └── screens/
│   │       └── brand_detail_screen.dart
│   │
│   └── note/
│       └── screens/
│           └── note_detail_screen.dart
│
├── shared/
│   ├── models/
│   │   ├── perfume_model.dart
│   │   ├── brand_model.dart
│   │   ├── note_model.dart
│   │   ├── log_model.dart
│   │   ├── review_model.dart
│   │   ├── list_model.dart
│   │   ├── profile_model.dart
│   │   └── activity_model.dart
│   ├── repositories/
│   │   ├── perfume_repository.dart
│   │   ├── log_repository.dart
│   │   ├── review_repository.dart
│   │   ├── list_repository.dart
│   │   ├── profile_repository.dart
│   │   └── follow_repository.dart
│   └── widgets/
│       ├── perfume_grid_card.dart
│       ├── star_display.dart
│       ├── note_chip.dart
│       ├── loading_indicator.dart
│       ├── empty_state.dart
│       └── error_widget.dart
│
└── l10n/                             # çoklu dil desteği (ileride)
    ├── app_en.arb
    └── app_tr.arb
```

---

## 7. UI/UX Tasarım Prensipleri

### 7.1 Renk Paleti
```
Primary:      #1A1A2E (koyu lacivert — ana renk)
Secondary:    #E94560 (mercan kırmızı — vurgu)
Accent:       #F5C518 (altın sarı — yıldızlar ve rating)
Background:   #FAFAFA (açık gri — arka plan)
Surface:      #FFFFFF (beyaz — kart arka planı)
Text Primary: #1A1A2E
Text Secondary: #6B7280
Border:       #E5E7EB

Dark Mode:
Background:   #0F0F1A
Surface:      #1A1A2E
Text Primary: #F9FAFB
Text Secondary: #9CA3AF
```

### 7.2 Tipografi
- Başlıklar: Inter Bold veya Outfit Bold
- Body: Inter Regular
- Parfüm isimleri: Playfair Display (serif — lüks hissi)

### 7.3 Tasarım İlkeleri
1. **Temiz ve minimal** — Fragrantica'nın kalabalık UI'ının tam tersi
2. **Görsel öncelikli** — parfüm görselleri büyük ve çekici
3. **Kolay loglama** — bir parfümü 3 dokunuşta logla
4. **Sosyal ilk** — feed ve aktiviteler ön planda
5. **Karanlık mod** — parfüm tutkunları genellikle premium his bekler

---

## 8. MVP Kapsam (v1.0)

### Dahil (Must Have)
- [x] Parfüm katalogu (arama, filtreleme, detay)
- [x] Koku piramidi görüntüleme
- [x] Kullanıcı kaydı ve girişi
- [x] Parfüm loglama (owned/tried/sampled/wishlist)
- [x] 0.5-5.0 puanlama
- [x] Basit yorum yazma
- [x] Profil sayfası (loglar, yorumlar)
- [x] Basit arama

### Dahil Değil (v2.0 için)
- [ ] Takip sistemi ve feed
- [ ] Liste oluşturma
- [ ] AI parfüm önerisi
- [ ] Koku profili analizi
- [ ] Bildirimler
- [ ] Detaylı puanlama (longevity, sillage)
- [ ] Mevsim/ortam önerileri
- [ ] Çoklu dil desteği

---

## 9. Başlangıç Adımları (Sırasıyla)

### Adım 1: Supabase Kurulumu
1. supabase.com'da yeni proje oluştur
2. SQL editöründe tüm tabloları oluştur (Bölüm 2'deki SQL'ler)
3. RLS politikalarını uygula
4. Trigger'ları oluştur
5. Auth'u yapılandır (Email + Google)

### Adım 2: Veri Yükleme
1. Parfumo CSV'yi indir
2. Python script ile temizle ve Supabase'e yükle
3. Veriyi doğrula (test sorguları çalıştır)

### Adım 3: Flutter Projesi
1. `flutter create scentbox`
2. Bağımlılıkları ekle: supabase_flutter, go_router, flutter_riverpod, cached_network_image
3. Supabase bağlantısını yapılandır
4. Auth akışını implement et
5. Home ekranını implement et
6. Parfüm detay ekranını implement et
7. Arama ekranını implement et
8. Log ve yorum özelliklerini implement et
9. Profil ekranını implement et

### Adım 4: Test & Yayın
1. iOS ve Android'de test et
2. App Store ve Google Play hesapları oluştur
3. Store listing'leri hazırla (ekran görüntüleri, açıklama)
4. Yayınla
