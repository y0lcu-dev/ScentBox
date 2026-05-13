-- =============================================================
-- ScentBox — Notifications & FCM device registry
-- Run after 003.
-- =============================================================

-- ── user_devices ─────────────────────────────────────────────────────────────
-- One row per (user, device). One user can have multiple devices.

CREATE TABLE IF NOT EXISTS user_devices (
  id           UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id      UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  fcm_token    TEXT NOT NULL,
  platform     TEXT CHECK (platform IN ('ios','android','web')),
  device_name  TEXT,
  created_at   TIMESTAMPTZ DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (fcm_token)
);

CREATE INDEX IF NOT EXISTS idx_user_devices_user ON user_devices(user_id);

ALTER TABLE user_devices ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users manage own devices" ON user_devices
  FOR ALL USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ── notifications ────────────────────────────────────────────────────────────
-- In-app notification feed (the Bildirimler tab).
-- Mirrors the kinds of events we'd push via FCM.

CREATE TABLE IF NOT EXISTS notifications (
  id            UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  recipient_id  UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  actor_id      UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  type          TEXT NOT NULL CHECK (type IN (
    'follow', 'like_review', 'review_on_log', 'list_like'
  )),

  -- Polymorphic refs (only one will be set per row depending on type)
  review_id     UUID REFERENCES reviews(id) ON DELETE CASCADE,
  list_id       UUID REFERENCES lists(id) ON DELETE CASCADE,
  perfume_id    UUID REFERENCES perfumes(id) ON DELETE CASCADE,

  read_at       TIMESTAMPTZ,
  created_at    TIMESTAMPTZ DEFAULT NOW(),

  CHECK (recipient_id != actor_id)  -- don't notify yourself
);

CREATE INDEX IF NOT EXISTS idx_notifications_recipient
  ON notifications(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_unread
  ON notifications(recipient_id) WHERE read_at IS NULL;

ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Recipients read own notifications" ON notifications
  FOR SELECT USING (auth.uid() = recipient_id);
CREATE POLICY "Recipients update own notifications" ON notifications
  FOR UPDATE USING (auth.uid() = recipient_id);

-- ── Triggers — auto-create notifications on social events ──────────────────

-- On new follow: notify the followed user.
CREATE OR REPLACE FUNCTION notify_on_follow()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.follower_id != NEW.following_id THEN
    INSERT INTO notifications (recipient_id, actor_id, type)
    VALUES (NEW.following_id, NEW.follower_id, 'follow');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_notify_on_follow ON follows;
CREATE TRIGGER trigger_notify_on_follow
  AFTER INSERT ON follows
  FOR EACH ROW EXECUTE FUNCTION notify_on_follow();

-- On review_likes insert: notify the review author.
CREATE OR REPLACE FUNCTION notify_on_review_like()
RETURNS TRIGGER AS $$
DECLARE
  review_author UUID;
BEGIN
  SELECT user_id INTO review_author FROM reviews WHERE id = NEW.review_id;
  IF review_author IS NOT NULL AND review_author != NEW.user_id THEN
    INSERT INTO notifications (recipient_id, actor_id, type, review_id)
    VALUES (review_author, NEW.user_id, 'like_review', NEW.review_id);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_notify_on_review_like ON review_likes;
CREATE TRIGGER trigger_notify_on_review_like
  AFTER INSERT ON review_likes
  FOR EACH ROW EXECUTE FUNCTION notify_on_review_like();

-- ── Helper: unread count (used by client to badge the tab) ──────────────────

CREATE OR REPLACE FUNCTION unread_notification_count(uid UUID)
RETURNS INTEGER AS $$
  SELECT COUNT(*)::INTEGER
  FROM notifications
  WHERE recipient_id = uid AND read_at IS NULL;
$$ LANGUAGE SQL STABLE;
