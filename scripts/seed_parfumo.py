"""
ScentBox — Parfumo CSV to Supabase Seed Script
================================================
Kaynak: https://github.com/rfordatascience/tidytuesday/blob/main/data/2024/2024-12-10/parfumo_data_clean.csv

Kurulum:
  pip install supabase pandas requests

Kullanım:
  python seed_parfumo.py
"""

import os
import re
import sys
import time
import requests
import pandas as pd
from supabase import create_client, Client

# ── Config ────────────────────────────────────────────────────────────────────
SUPABASE_URL = "https://hiaduaezygbcaxipxtzy.supabase.co"
SUPABASE_SERVICE_KEY = os.environ.get("SUPABASE_SERVICE_KEY", "")  # set env var!

CSV_URL = (
    "https://raw.githubusercontent.com/rfordatascience/tidytuesday/"
    "main/data/2024/2024-12-10/parfumo_data_clean.csv"
)
LOCAL_CSV = "parfumo_data_clean.csv"
BATCH_SIZE = 500  # rows per upsert call
MAX_PERFUMES = None  # set to e.g. 5000 to limit (None = all)

# ── Helpers ───────────────────────────────────────────────────────────────────

def slugify(text: str) -> str:
    """Convert text to URL-safe slug."""
    if not text:
        return ""
    text = text.lower().strip()
    text = re.sub(r"[^\w\s-]", "", text)
    text = re.sub(r"[\s_]+", "-", text)
    text = re.sub(r"-+", "-", text)
    return text.strip("-")[:120]


def parse_list(value) -> list[str]:
    """Parse comma-separated string into cleaned list."""
    if pd.isna(value) or not str(value).strip():
        return []
    return [item.strip() for item in str(value).split(",") if item.strip()]


def normalize_concentration(value) -> str | None:
    mapping = {
        "edp": "Eau de Parfum",
        "eau de parfum": "Eau de Parfum",
        "edt": "Eau de Toilette",
        "eau de toilette": "Eau de Toilette",
        "parfum": "Parfum",
        "extrait": "Parfum",
        "edc": "Eau de Cologne",
        "eau de cologne": "Eau de Cologne",
        "edc/edt": "Eau de Cologne",
        "edp/edt": "Eau de Parfum",
    }
    if pd.isna(value):
        return None
    return mapping.get(str(value).lower().strip(), str(value).strip() or None)


def normalize_gender(value) -> str | None:
    if pd.isna(value):
        return "unisex"
    v = str(value).lower().strip()
    if "men" in v and "women" not in v:
        return "men"
    if "women" in v or "woman" in v or "female" in v:
        return "women"
    return "unisex"


def batched(lst, n):
    for i in range(0, len(lst), n):
        yield lst[i : i + n]


# ── Main ──────────────────────────────────────────────────────────────────────

def main():
    if not SUPABASE_SERVICE_KEY:
        print(
            "ERROR: Set SUPABASE_SERVICE_KEY environment variable.\n"
            "  Windows PowerShell: $env:SUPABASE_SERVICE_KEY='your-service-role-key'\n"
            "  Mac/Linux:          export SUPABASE_SERVICE_KEY='your-service-role-key'\n"
            "Get it from: Supabase Dashboard → Project Settings → API → service_role key"
        )
        sys.exit(1)

    supabase: Client = create_client(SUPABASE_URL, SUPABASE_SERVICE_KEY)
    print("✓ Supabase bağlantısı kuruldu")

    # ── 1. Download CSV ────────────────────────────────────────────────────────
    if not os.path.exists(LOCAL_CSV):
        print(f"CSV indiriliyor: {CSV_URL}")
        r = requests.get(CSV_URL, timeout=60)
        r.raise_for_status()
        with open(LOCAL_CSV, "wb") as f:
            f.write(r.content)
        print(f"✓ CSV indirildi ({os.path.getsize(LOCAL_CSV) // 1024} KB)")
    else:
        print(f"✓ Mevcut CSV kullanılıyor: {LOCAL_CSV}")

    df = pd.read_csv(LOCAL_CSV)
    print(f"✓ {len(df):,} parfüm yüklendi")

    if MAX_PERFUMES:
        df = df.head(MAX_PERFUMES)
        print(f"  (İlk {MAX_PERFUMES} satır işleniyor)")

    # ── 2. Brands ─────────────────────────────────────────────────────────────
    print("\n── Markalar yükleniyor...")
    brands_raw = df["Brand"].dropna().unique()
    brand_rows = [
        {"name": b.strip(), "slug": slugify(b.strip())}
        for b in brands_raw
        if b.strip()
    ]
    # Remove slug duplicates
    seen_slugs: set[str] = set()
    unique_brands = []
    for row in brand_rows:
        if row["slug"] not in seen_slugs:
            seen_slugs.add(row["slug"])
            unique_brands.append(row)

    inserted_brands = 0
    for batch in batched(unique_brands, BATCH_SIZE):
        supabase.table("brands").upsert(batch, on_conflict="slug").execute()
        inserted_brands += len(batch)
    print(f"✓ {inserted_brands} marka eklendi")

    # Fetch brand name → id map
    brand_resp = supabase.table("brands").select("id, name").execute()
    brand_map = {r["name"]: r["id"] for r in brand_resp.data}

    # ── 3. Notes ──────────────────────────────────────────────────────────────
    print("\n── Notalar yükleniyor...")
    all_notes: set[str] = set()
    for col in ["Top_Notes", "Middle_Notes", "Base_Notes"]:
        if col in df.columns:
            for val in df[col].dropna():
                all_notes.update(parse_list(val))

    note_rows = [
        {"name": n, "slug": slugify(n)}
        for n in all_notes
        if n and len(n) > 1
    ]
    seen_slugs = set()
    unique_notes = []
    for row in note_rows:
        if row["slug"] not in seen_slugs:
            seen_slugs.add(row["slug"])
            unique_notes.append(row)

    for batch in batched(unique_notes, BATCH_SIZE):
        supabase.table("notes").upsert(batch, on_conflict="slug").execute()
    print(f"✓ {len(unique_notes)} nota eklendi")

    note_resp = supabase.table("notes").select("id, name").execute()
    note_map = {r["name"]: r["id"] for r in note_resp.data}

    # ── 4. Accords ────────────────────────────────────────────────────────────
    print("\n── Accord'lar yükleniyor...")
    all_accords: set[str] = set()
    if "Main_Accords" in df.columns:
        for val in df["Main_Accords"].dropna():
            all_accords.update(parse_list(val))

    accord_rows = [
        {"name": a, "slug": slugify(a)}
        for a in all_accords
        if a and len(a) > 1
    ]
    seen_slugs = set()
    unique_accords = []
    for row in accord_rows:
        if row["slug"] not in seen_slugs:
            seen_slugs.add(row["slug"])
            unique_accords.append(row)

    for batch in batched(unique_accords, BATCH_SIZE):
        supabase.table("accords").upsert(batch, on_conflict="slug").execute()
    print(f"✓ {len(unique_accords)} accord eklendi")

    accord_resp = supabase.table("accords").select("id, name").execute()
    accord_map = {r["name"]: r["id"] for r in accord_resp.data}

    # ── 5. Perfumes ───────────────────────────────────────────────────────────
    print("\n── Parfümler yükleniyor...")
    perfume_rows = []
    slug_counter: dict[str, int] = {}

    for _, row in df.iterrows():
        brand_name = str(row.get("Brand", "")).strip()
        brand_id = brand_map.get(brand_name)
        if not brand_id:
            continue

        name = str(row.get("Name", "")).strip()
        if not name:
            continue

        base_slug = slugify(f"{brand_name}-{name}")
        if base_slug in slug_counter:
            slug_counter[base_slug] += 1
            slug = f"{base_slug}-{slug_counter[base_slug]}"
        else:
            slug_counter[base_slug] = 0
            slug = base_slug

        # Rating
        avg_rating = None
        try:
            v = float(row.get("Rating", 0) or 0)
            avg_rating = round(min(max(v, 0), 5), 2) if v > 0 else None
        except (ValueError, TypeError):
            pass

        rating_count = 0
        try:
            rating_count = int(float(row.get("Rating_Count", 0) or 0))
        except (ValueError, TypeError):
            pass

        year = None
        try:
            y = int(float(row.get("Year", 0) or 0))
            year = y if 1900 <= y <= 2026 else None
        except (ValueError, TypeError):
            pass

        perfume_rows.append({
            "name": name,
            "slug": slug,
            "brand_id": brand_id,
            "gender": normalize_gender(row.get("Gender")),
            "release_year": year,
            "concentration": normalize_concentration(row.get("Concentration")),
            "perfumer": str(row.get("Perfumer", "")).strip() or None,
            "avg_rating": avg_rating,
            "rating_count": rating_count,
            "source_url": str(row.get("URL", "")).strip() or None,
        })

    total_perfumes = len(perfume_rows)
    inserted = 0
    for batch in batched(perfume_rows, BATCH_SIZE):
        supabase.table("perfumes").upsert(batch, on_conflict="slug").execute()
        inserted += len(batch)
        print(f"  {inserted}/{total_perfumes} parfüm...", end="\r")

    print(f"\n✓ {total_perfumes} parfüm eklendi")

    # ── 6. Fetch perfume slug → id map ────────────────────────────────────────
    print("\n── Parfüm ID'leri alınıyor...")
    all_perf = []
    page = 0
    while True:
        resp = (
            supabase.table("perfumes")
            .select("id, slug")
            .range(page * 1000, (page + 1) * 1000 - 1)
            .execute()
        )
        if not resp.data:
            break
        all_perf.extend(resp.data)
        page += 1
    perf_slug_map = {r["slug"]: r["id"] for r in all_perf}
    print(f"✓ {len(perf_slug_map)} parfüm ID'si alındı")

    # ── 7. Perfume Notes ──────────────────────────────────────────────────────
    print("\n── Koku notaları yükleniyor...")
    note_relations = []
    slug_counter_copy = {}

    for _, row in df.iterrows():
        brand_name = str(row.get("Brand", "")).strip()
        name = str(row.get("Name", "")).strip()
        if not name or not brand_name:
            continue

        base_slug = slugify(f"{brand_name}-{name}")
        if base_slug in slug_counter_copy:
            slug_counter_copy[base_slug] += 1
            slug = f"{base_slug}-{slug_counter_copy[base_slug]}"
        else:
            slug_counter_copy[base_slug] = 0
            slug = base_slug

        perfume_id = perf_slug_map.get(slug)
        if not perfume_id:
            continue

        for layer, col in [("top", "Top_Notes"), ("middle", "Middle_Notes"), ("base", "Base_Notes")]:
            if col not in df.columns:
                continue
            for note_name in parse_list(row.get(col)):
                note_id = note_map.get(note_name)
                if note_id:
                    note_relations.append({
                        "perfume_id": perfume_id,
                        "note_id": note_id,
                        "layer": layer,
                    })

    inserted = 0
    for batch in batched(note_relations, BATCH_SIZE):
        supabase.table("perfume_notes").upsert(
            batch, on_conflict="perfume_id,note_id,layer"
        ).execute()
        inserted += len(batch)

    print(f"✓ {inserted} nota ilişkisi eklendi")

    # ── 8. Perfume Accords ────────────────────────────────────────────────────
    if "Main_Accords" in df.columns:
        print("\n── Accord ilişkileri yükleniyor...")
        accord_relations = []
        slug_counter_copy2 = {}

        for _, row in df.iterrows():
            brand_name = str(row.get("Brand", "")).strip()
            name = str(row.get("Name", "")).strip()
            if not name or not brand_name:
                continue

            base_slug = slugify(f"{brand_name}-{name}")
            if base_slug in slug_counter_copy2:
                slug_counter_copy2[base_slug] += 1
                slug = f"{base_slug}-{slug_counter_copy2[base_slug]}"
            else:
                slug_counter_copy2[base_slug] = 0
                slug = base_slug

            perfume_id = perf_slug_map.get(slug)
            if not perfume_id:
                continue

            accords_list = parse_list(row.get("Main_Accords"))
            for i, accord_name in enumerate(accords_list):
                accord_id = accord_map.get(accord_name)
                if accord_id:
                    # Approximate strength: first accord = 100, each subsequent drops
                    strength = max(100 - i * 15, 20)
                    accord_relations.append({
                        "perfume_id": perfume_id,
                        "accord_id": accord_id,
                        "strength": strength,
                    })

        inserted = 0
        for batch in batched(accord_relations, BATCH_SIZE):
            supabase.table("perfume_accords").upsert(
                batch, on_conflict="perfume_id,accord_id"
            ).execute()
            inserted += len(batch)

        print(f"✓ {inserted} accord ilişkisi eklendi")

    print("\n🎉 Seed tamamlandı!")
    print(f"   Markalar: {len(unique_brands)}")
    print(f"   Notalar:  {len(unique_notes)}")
    print(f"   Accord'lar: {len(unique_accords)}")
    print(f"   Parfümler: {total_perfumes}")


if __name__ == "__main__":
    main()
