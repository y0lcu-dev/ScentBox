"""
ScentBox — Perfume Image Enrichment
====================================
Visits each perfume's `source_url` (Parfumo page), extracts the og:image,
downloads the image, resizes a thumbnail, uploads both to Supabase Storage
(bucket: 'perfume-images'), and updates perfumes.image_url + thumbnail_url.

Run AFTER migration 003_storage_buckets.sql is applied.

Requirements:
  pip install supabase requests beautifulsoup4 Pillow

Setup:
  export SUPABASE_SERVICE_KEY="..."   # from Supabase → Settings → API → service_role

Usage:
  python scripts/enrich_perfume_images.py                # process up to 200 perfumes
  python scripts/enrich_perfume_images.py --limit 5000   # bigger batch
  python scripts/enrich_perfume_images.py --slug dior-sauvage   # single perfume

Notes:
  - Respects polite delay (DEFAULT_DELAY) between requests.
  - Skips perfumes that already have an image_url.
  - Source page TOS — review Parfumo's terms before bulk usage.
"""

from __future__ import annotations

import argparse
import io
import os
import re
import sys
import time
from typing import Optional

import requests
from bs4 import BeautifulSoup
from PIL import Image
from supabase import create_client, Client

# ── Config ────────────────────────────────────────────────────────────────────

SUPABASE_URL = os.environ.get(
    "SUPABASE_URL", "https://hiaduaezygbcaxipxtzy.supabase.co"
)
SUPABASE_SERVICE_KEY = os.environ.get("SUPABASE_SERVICE_KEY", "")

BUCKET = "perfume-images"
USER_AGENT = (
    "Mozilla/5.0 (compatible; ScentBoxBot/0.1; +https://scentbox.app)"
)

DEFAULT_DELAY = 1.5      # seconds between requests
DEFAULT_LIMIT = 200      # rows per run
THUMB_MAX = 400          # max dimension for thumbnail
ORIGINAL_MAX = 1200      # max dimension for original
JPEG_QUALITY = 82

# ── Helpers ───────────────────────────────────────────────────────────────────


def fetch_og_image(url: str, session: requests.Session) -> Optional[str]:
    """Visit page and return og:image content."""
    try:
        r = session.get(url, timeout=20)
        r.raise_for_status()
    except requests.RequestException as e:
        print(f"  ! page fetch failed: {e}")
        return None

    soup = BeautifulSoup(r.text, "html.parser")
    og = soup.find("meta", property="og:image")
    if og and og.get("content"):
        return og["content"].strip()

    # Fallback: any large product image in main content
    img = soup.select_one("img.image_large, img#mainpicbox, img.perfume-image")
    if img and img.get("src"):
        src = img["src"]
        if src.startswith("//"):
            return "https:" + src
        if src.startswith("/"):
            return "https://www.parfumo.com" + src
        return src

    return None


def download_image(url: str, session: requests.Session) -> Optional[bytes]:
    try:
        r = session.get(url, timeout=30)
        r.raise_for_status()
        return r.content
    except requests.RequestException as e:
        print(f"  ! image download failed: {e}")
        return None


def encode_jpeg(raw: bytes, max_size: int) -> bytes:
    """Resize to fit max_size on longest edge, re-encode as JPEG."""
    img = Image.open(io.BytesIO(raw))
    if img.mode in ("RGBA", "P"):
        # Flatten transparency over white for JPEG
        bg = Image.new("RGB", img.size, (255, 255, 255))
        bg.paste(img, mask=img.split()[-1] if img.mode == "RGBA" else None)
        img = bg
    elif img.mode != "RGB":
        img = img.convert("RGB")

    w, h = img.size
    longest = max(w, h)
    if longest > max_size:
        scale = max_size / longest
        img = img.resize((int(w * scale), int(h * scale)), Image.LANCZOS)

    out = io.BytesIO()
    img.save(out, format="JPEG", quality=JPEG_QUALITY, optimize=True)
    return out.getvalue()


def upload_image(
    supabase: Client,
    path: str,
    data: bytes,
    content_type: str = "image/jpeg",
) -> str:
    """Upload bytes to Storage and return public URL."""
    storage = supabase.storage.from_(BUCKET)
    storage.upload(
        path=path,
        file=data,
        file_options={
            "content-type": content_type,
            "upsert": "true",
            "cache-control": "31536000",
        },
    )
    return storage.get_public_url(path)


# ── Main ──────────────────────────────────────────────────────────────────────


def main(limit: int, delay: float, slug: Optional[str], overwrite: bool):
    if not SUPABASE_SERVICE_KEY:
        print("ERROR: SUPABASE_SERVICE_KEY env var not set")
        sys.exit(1)

    supabase: Client = create_client(SUPABASE_URL, SUPABASE_SERVICE_KEY)

    # Fetch perfumes that need images
    query = supabase.table("perfumes").select("id, slug, source_url, image_url")
    if slug:
        query = query.eq("slug", slug)
    else:
        if not overwrite:
            query = query.is_("image_url", "null")
        query = query.not_.is_("source_url", "null").limit(limit)

    rows = query.execute().data
    if not rows:
        print("No perfumes to process.")
        return

    print(f"Processing {len(rows)} perfumes…")
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT})

    success = 0
    skipped = 0
    failed = 0

    for i, row in enumerate(rows, 1):
        slug_ = row["slug"]
        source_url = row.get("source_url")
        print(f"[{i}/{len(rows)}] {slug_}")

        if not source_url:
            print("  - no source_url, skip")
            skipped += 1
            continue

        og_url = fetch_og_image(source_url, session)
        if not og_url:
            print("  - no og:image found")
            failed += 1
            time.sleep(delay)
            continue

        raw = download_image(og_url, session)
        if not raw:
            failed += 1
            time.sleep(delay)
            continue

        try:
            original = encode_jpeg(raw, ORIGINAL_MAX)
            thumb = encode_jpeg(raw, THUMB_MAX)
        except Exception as e:
            print(f"  ! image processing failed: {e}")
            failed += 1
            time.sleep(delay)
            continue

        try:
            image_url = upload_image(supabase, f"{slug_}.jpg", original)
            thumb_url = upload_image(
                supabase, f"thumbs/{slug_}.jpg", thumb
            )
        except Exception as e:
            print(f"  ! upload failed: {e}")
            failed += 1
            time.sleep(delay)
            continue

        supabase.table("perfumes").update(
            {"image_url": image_url, "thumbnail_url": thumb_url}
        ).eq("id", row["id"]).execute()

        print(f"  ✓ uploaded ({len(original) // 1024}KB + {len(thumb) // 1024}KB)")
        success += 1
        time.sleep(delay)

    print()
    print(f"Done. ✓ {success}   - {skipped} skipped   ✗ {failed} failed")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--limit", type=int, default=DEFAULT_LIMIT)
    ap.add_argument("--delay", type=float, default=DEFAULT_DELAY)
    ap.add_argument("--slug", help="Process a single perfume by slug")
    ap.add_argument(
        "--overwrite",
        action="store_true",
        help="Re-fetch images even if image_url is already set",
    )
    args = ap.parse_args()
    main(args.limit, args.delay, args.slug, args.overwrite)
