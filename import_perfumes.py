"""
ScentBox — Fragrantica Dataset Importer
Reads fra_cleaned.csv and bulk-inserts into Supabase.

Requirements:
  pip install supabase

Setup:
  1. Supabase dashboard → Settings → API
  2. Copy the "service_role" key (NOT anon key — needs to bypass RLS)
  3. Paste it as SERVICE_ROLE_KEY below
"""

import csv
import re
import uuid
import sys

from supabase import create_client

# ─── Config ───────────────────────────────────────────────────────────────────

SUPABASE_URL = "https://hiaduaezygbcaxipxtzy.supabase.co"
SERVICE_ROLE_KEY = "YOUR_SUPABASE_SERVICE_ROLE_KEY"  # Supabase → Settings → API → service_role

DATASET_PATH = (
    r"C:\Users\furkan.yolcu\.cache\kagglehub\datasets"
    r"\olgagmiufana1\fragrantica-com-fragrance-dataset\versions\3\fra_cleaned.csv"
)

BATCH_SIZE = 200  # rows per Supabase request

# ─── Helpers ─────────────────────────────────────────────────────────────────

def slugify(text: str) -> str:
    """Convert text to URL-friendly slug."""
    text = text.lower().strip()
    text = re.sub(r"['\"]", "", text)
    text = re.sub(r"[^a-z0-9]+", "-", text)
    return text.strip("-")


def title_from_slug(slug: str) -> str:
    """'jean-paul-gaultier' → 'Jean Paul Gaultier'"""
    return " ".join(w.capitalize() for w in slug.replace("-", " ").split())


def normalize_rating(raw: str) -> float | None:
    """'1,42' or '1.42' → 1.42"""
    try:
        return float(raw.replace(",", "."))
    except (ValueError, AttributeError):
        return None


def parse_gender(raw: str) -> str:
    raw = raw.lower().strip()
    if "women and men" in raw or "unisex" in raw:
        return "unisex"
    if "women" in raw:
        return "women"
    if "men" in raw:
        return "men"
    return "unisex"


NOTE_CATEGORY_MAP = {
    # citrus
    "lemon": "citrus", "lime": "citrus", "orange": "citrus",
    "bergamot": "citrus", "grapefruit": "citrus", "mandarin": "citrus",
    "yuzu": "citrus", "citrus": "citrus", "tangerine": "citrus",
    # floral
    "rose": "floral", "jasmine": "floral", "lily": "floral",
    "violet": "floral", "iris": "floral", "tuberose": "floral",
    "peony": "floral", "magnolia": "floral", "freesia": "floral",
    "gardenia": "floral", "ylang": "floral", "neroli": "floral",
    "lavender": "floral", "geranium": "floral", "floral": "floral",
    # woody
    "cedar": "woody", "sandalwood": "woody", "oud": "woody",
    "vetiver": "woody", "patchouli": "woody", "wood": "woody",
    "woody": "woody", "guaiac": "woody", "birch": "woody",
    "pine": "woody", "fir": "woody", "bamboo": "woody",
    # spicy
    "pepper": "spicy", "cardamom": "spicy", "cinnamon": "spicy",
    "nutmeg": "spicy", "clove": "spicy", "ginger": "spicy",
    "saffron": "spicy", "spicy": "spicy", "chili": "spicy",
    # fruity
    "apple": "fruity", "peach": "fruity", "raspberry": "fruity",
    "strawberry": "fruity", "pear": "fruity", "plum": "fruity",
    "cherry": "fruity", "blackcurrant": "fruity", "fig": "fruity",
    "mango": "fruity", "pineapple": "fruity", "fruity": "fruity",
    # green
    "mint": "green", "grass": "green", "tea": "green",
    "basil": "green", "green": "green", "oakmoss": "green",
    "galbanum": "green", "hay": "green",
    # musk / oriental
    "musk": "musk", "amber": "oriental", "vanilla": "oriental",
    "tonka": "oriental", "benzoin": "oriental", "incense": "oriental",
    "resin": "oriental", "oriental": "oriental", "labdanum": "oriental",
}


def note_category(name: str) -> str | None:
    low = name.lower()
    for keyword, cat in NOTE_CATEGORY_MAP.items():
        if keyword in low:
            return cat
    return None


def batched(lst, size):
    for i in range(0, len(lst), size):
        yield lst[i : i + size]


# ─── Parse CSV ────────────────────────────────────────────────────────────────

print("Reading dataset...")

brands: dict[str, dict] = {}      # slug → row
notes: dict[str, dict] = {}       # slug → row
accords: dict[str, dict] = {}     # slug → row

perfume_rows: list[dict] = []

# perfume_slug → [(note_slug, layer), ...]
perfume_note_links: dict[str, list[tuple[str, str]]] = {}
# perfume_slug → [accord_slug, ...]
perfume_accord_links: dict[str, list[str]] = {}

with open(DATASET_PATH, encoding="latin-1") as f:
    reader = csv.DictReader(f, delimiter=";")
    for row in reader:
        brand_slug = slugify(row["Brand"])
        if not brand_slug:
            continue

        if brand_slug not in brands:
            brands[brand_slug] = {
                "id": str(uuid.uuid4()),
                "slug": brand_slug,
                "name": title_from_slug(brand_slug),
                "country": row["Country"].strip() or None,
            }

        perfume_slug = row["Perfume"].strip()
        if not perfume_slug:
            continue

        # Some rows have duplicate slugs — skip them
        if perfume_slug in perfume_note_links:
            continue

        rating = normalize_rating(row.get("Rating Value", ""))
        try:
            year = int(row["Year"]) if row["Year"].strip().isdigit() else None
        except (ValueError, KeyError):
            year = None

        try:
            rating_count = int(row.get("Rating Count", "0").strip()) if row.get("Rating Count", "").strip().isdigit() else 0
        except ValueError:
            rating_count = 0

        perfumer = row.get("Perfumer1", "").strip() or None
        if perfumer and perfumer.lower() == "unknown":
            perfumer = None

        perfume_rows.append({
            "id": str(uuid.uuid4()),
            "slug": perfume_slug,
            "name": title_from_slug(perfume_slug),
            "brand_slug": brand_slug,  # temp — replaced with brand_id later
            "gender": parse_gender(row.get("Gender", "unisex")),
            "release_year": year,
            "avg_rating": rating,
            "rating_count": rating_count,
            "perfumer": perfumer,
        })

        # Notes
        perfume_note_links[perfume_slug] = []
        for layer, col in [("top", "Top"), ("middle", "Middle"), ("base", "Base")]:
            raw = row.get(col, "").strip()
            if not raw:
                continue
            for note_name in raw.split(","):
                note_name = note_name.strip()
                if not note_name:
                    continue
                note_slug = slugify(note_name)
                if note_slug and note_slug not in notes:
                    notes[note_slug] = {
                        "id": str(uuid.uuid4()),
                        "slug": note_slug,
                        "name": note_name.title(),
                        "category": note_category(note_name),
                    }
                if note_slug:
                    perfume_note_links[perfume_slug].append((note_slug, layer))

        # Accords
        perfume_accord_links[perfume_slug] = []
        for col in ["mainaccord1", "mainaccord2", "mainaccord3", "mainaccord4", "mainaccord5"]:
            accord_name = row.get(col, "").strip()
            if not accord_name:
                continue
            accord_slug = slugify(accord_name)
            if accord_slug and accord_slug not in accords:
                accords[accord_slug] = {
                    "id": str(uuid.uuid4()),
                    "slug": accord_slug,
                    "name": accord_name.title(),
                }
            if accord_slug:
                perfume_accord_links[perfume_slug].append(accord_slug)

print(f"  Brands:   {len(brands):,}")
print(f"  Perfumes: {len(perfume_rows):,}")
print(f"  Notes:    {len(notes):,}")
print(f"  Accords:  {len(accords):,}")

# ─── Connect to Supabase ──────────────────────────────────────────────────────

if SERVICE_ROLE_KEY == "BURAYA_SERVICE_ROLE_KEY_GIR":
    print("\nERROR: SERVICE_ROLE_KEY not set!")
    sys.exit(1)

print("\nConnecting to Supabase...")
supabase = create_client(SUPABASE_URL, SERVICE_ROLE_KEY)


def bulk_upsert(table: str, rows: list[dict], conflict_col: str = "slug", ignore_duplicates: bool = True):
    """Batch upsert with progress. ignore_duplicates=True skips existing rows (safe for re-runs)."""
    total = len(rows)
    done = 0
    for batch in batched(rows, BATCH_SIZE):
        supabase.table(table).upsert(
            batch, on_conflict=conflict_col, ignore_duplicates=ignore_duplicates
        ).execute()
        done += len(batch)
        print(f"  {done}/{total}", end="\r")
    print(f"  {total}/{total} done")


def fetch_all(table: str, cols: str) -> list[dict]:
    """Fetch all rows with pagination (Supabase default limit is 1000)."""
    all_rows = []
    page_size = 1000
    offset = 0
    while True:
        batch = (
            supabase.table(table)
            .select(cols)
            .range(offset, offset + page_size - 1)
            .execute()
            .data
        )
        all_rows.extend(batch)
        if len(batch) < page_size:
            break
        offset += page_size
    return all_rows


# ─── Insert Brands ────────────────────────────────────────────────────────────

print("\nInserting brands...")
brand_list = list(brands.values())
bulk_upsert("brands", brand_list)

# Fetch brand slug → id map
print("  Fetching brand IDs...")
fetched_brands = fetch_all("brands", "id, slug")
brand_id_map = {r["slug"]: r["id"] for r in fetched_brands}

# ─── Insert Notes ─────────────────────────────────────────────────────────────

print("\nInserting notes...")
note_list = list(notes.values())
bulk_upsert("notes", note_list)

print("  Fetching note IDs...")
fetched_notes = fetch_all("notes", "id, slug")
note_id_map = {r["slug"]: r["id"] for r in fetched_notes}

# ─── Insert Accords ───────────────────────────────────────────────────────────

print("\nInserting accords...")
accord_list = list(accords.values())
bulk_upsert("accords", accord_list)

print("  Fetching accord IDs...")
fetched_accords = fetch_all("accords", "id, slug")
accord_id_map = {r["slug"]: r["id"] for r in fetched_accords}

# ─── Insert Perfumes ──────────────────────────────────────────────────────────

print("\nInserting perfumes...")
perfume_insert_rows = []
perfume_slug_to_id: dict[str, str] = {}

for p in perfume_rows:
    brand_id = brand_id_map.get(p["brand_slug"])
    if not brand_id:
        continue
    row_id = p["id"]
    perfume_slug_to_id[p["slug"]] = row_id
    perfume_insert_rows.append({
        "id": row_id,
        "slug": p["slug"],
        "name": p["name"],
        "brand_id": brand_id,
        "gender": p["gender"],
        "release_year": p["release_year"],
        "avg_rating": p["avg_rating"],
        "rating_count": p["rating_count"],
        "perfumer": p["perfumer"],
    })

bulk_upsert("perfumes", perfume_insert_rows)

# Fetch back perfume slug → id (in case of conflict on existing data)
print("  Fetching perfume IDs...")
fetched_perfumes = fetch_all("perfumes", "id, slug")
perfume_slug_to_id = {r["slug"]: r["id"] for r in fetched_perfumes}

# ─── Insert Perfume Notes ─────────────────────────────────────────────────────

print("\nInserting perfume_notes...")
pn_rows = []
for perfume_slug, links in perfume_note_links.items():
    perfume_id = perfume_slug_to_id.get(perfume_slug)
    if not perfume_id:
        continue
    seen = set()
    for note_slug, layer in links:
        note_id = note_id_map.get(note_slug)
        if not note_id:
            continue
        key = (perfume_id, note_id, layer)
        if key in seen:
            continue
        seen.add(key)
        pn_rows.append({
            "perfume_id": perfume_id,
            "note_id": note_id,
            "layer": layer,
        })

total = len(pn_rows)
done = 0
for batch in batched(pn_rows, BATCH_SIZE):
    supabase.table("perfume_notes").upsert(
        batch, on_conflict="perfume_id,note_id,layer"
    ).execute()
    done += len(batch)
    print(f"  {done}/{total}", end="\r")
print(f"  {total}/{total} done")

# ─── Insert Perfume Accords ───────────────────────────────────────────────────

print("\nInserting perfume_accords...")
pa_rows = []
for perfume_slug, accord_slugs in perfume_accord_links.items():
    perfume_id = perfume_slug_to_id.get(perfume_slug)
    if not perfume_id:
        continue
    seen_accords = set()
    for i, accord_slug in enumerate(accord_slugs):
        accord_id = accord_id_map.get(accord_slug)
        if not accord_id or accord_slug in seen_accords:
            continue
        seen_accords.add(accord_slug)
        # strength: first accord = 100, then decreasing
        strength = round(100 - i * 15)
        pa_rows.append({
            "perfume_id": perfume_id,
            "accord_id": accord_id,
            "strength": max(strength, 10),
        })

total = len(pa_rows)
done = 0
for batch in batched(pa_rows, BATCH_SIZE):
    supabase.table("perfume_accords").upsert(
        batch, on_conflict="perfume_id,accord_id"
    ).execute()
    done += len(batch)
    print(f"  {done}/{total}", end="\r")
print(f"  {total}/{total} done")

# ─── Done ─────────────────────────────────────────────────────────────────────

print("\nImport complete!")
print(f"   {len(brand_id_map):,} brands")
print(f"   {len(perfume_slug_to_id):,} perfumes")
print(f"   {len(note_id_map):,} notes")
print(f"   {len(accord_id_map):,} accords")
print(f"   {len(pn_rows):,} perfume_note links")
print(f"   {len(pa_rows):,} perfume_accord links")
