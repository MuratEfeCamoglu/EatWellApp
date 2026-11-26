"""Build full-column ER posters from the checked-in cloud and Drift schemas.

The Supabase-managed auth.users box intentionally shows only the four fields
needed to explain account ownership. Every application-owned SQL column is
derived from the repository migrations or Drift schema v2.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from reportlab.pdfgen import canvas as pdf_canvas

import generate_er_diagrams as base


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "er"
TABLE_NAMES = (
    "profiles", "food_log_entries", "water_logs", "weight_entries",
    "custom_foods",
)
SQL_TYPES = "double precision|text\\[\\]|uuid|bigint|integer|text"


def cloud_columns() -> dict[str, list[tuple[str, str, str]]]:
    sql = (ROOT / "supabase/migrations/20261007140000_initial_schema.sql").read_text(
        encoding="utf-8"
    )
    second = (ROOT / "supabase/migrations/20261008090000_profile_weight.sql").read_text(
        encoding="utf-8"
    )
    tables: dict[str, list[tuple[str, str, str]]] = {}
    for name in TABLE_NAMES:
        block = re.search(rf"create table public\.{name}\s*\((.*?)\n\);", sql, re.S | re.I)
        assert block, f"Cloud table missing: {name}"
        columns: list[tuple[str, str, str]] = []
        for line in block.group(1).splitlines():
            match = re.match(rf"^  ([a-z_]+) ({SQL_TYPES})(?=\s|,|$)", line, re.I)
            if not match:
                continue
            field, kind = match.group(1), match.group(2).upper()
            rest = line[match.end():].lower()
            nullable = "not null" not in rest and "primary key" not in rest
            if nullable:
                kind += "?"
            key = "PK/FK" if name == "profiles" and field == "user_id" else (
                "PK" if field == "id" else "FK" if field == "user_id" else ""
            )
            columns.append((field, kind, key))
        tables[name] = columns
    assert re.search(r"add column weight_kg double precision", second)
    tables["profiles"].append(("weight_kg", "DOUBLE PRECISION?", ""))
    assert {k: len(v) for k, v in tables.items()} == {
        "profiles": 22, "food_log_entries": 19, "water_logs": 8,
        "weight_entries": 9, "custom_foods": 15,
    }
    return tables


def local_columns() -> dict[str, list[tuple[str, str, str]]]:
    schema = json.loads(
        (ROOT / "drift_schemas/app_database/drift_schema_v2.json").read_text(
            encoding="utf-8"
        )
    )
    result: dict[str, list[tuple[str, str, str]]] = {}
    kinds = {"string": "TEXT", "int": "INTEGER", "double": "REAL"}
    for entity in schema["entities"]:
        if entity["type"] != "table":
            continue
        name = entity["data"]["name"]
        columns = []
        for raw in entity["data"]["columns"]:
            field = raw["name"]
            kind = kinds[raw["moor_type"]] + ("?" if raw["nullable"] else "")
            key = "PK" if field == ("entity" if name == "sync_state" else "id") else (
                "UK" if name == "water_logs" and field == "date" else ""
            )
            columns.append((field, kind, key))
        assert not entity["references"], f"Unexpected local FK on {name}"
        result[name] = columns
    assert {k: len(v) for k, v in result.items()} == {
        "food_log_entries": 19, "water_logs": 8, "weight_entries": 9,
        "custom_foods": 15, "sync_state": 2,
    }
    return result


def mermaid(cloud: dict[str, list[tuple[str, str, str]]],
            local: dict[str, list[tuple[str, str, str]]]) -> None:
    def kind_token(value: str) -> str:
        return value.replace("DOUBLE PRECISION", "DOUBLE_PRECISION").replace(
            "TEXT[]", "TEXT_ARRAY"
        ).replace("?", "_NULL").replace(" ", "_").lower()

    cloud_rows = ["erDiagram", "    %% Complete public tables from migration SQL.",
                  "    %% Supabase-managed auth.users has selected account fields only."]
    entities = {name: "".join(part.title() for part in name.split("_")) for name in TABLE_NAMES}
    cloud_rows.extend([
        '    AuthUsers["auth.users (selected fields)"] {',
        "        uuid id PK", "        varchar_255_null email",
        '        varchar_255_null encrypted_password "password hash"',
        "        timestamptz_null created_at", "    }",
    ])
    for name, columns in cloud.items():
        cloud_rows.append(f'    {entities[name]}["public.{name}"] {{')
        for field, kind, key in columns:
            cloud_rows.append(f"        {kind_token(kind)} {field}{' ' + key.replace('/', ', ') if key else ''}")
        cloud_rows.append("    }")
    for name in TABLE_NAMES:
        relation = "o|" if name == "profiles" else "o{"
        cloud_rows.append(
            f'    AuthUsers ||--{relation} {entities[name]} : "{name}.user_id -> auth.users.id"'
        )
    (OUT / "denge_bulut_er_tam.mmd").write_text("\n".join(cloud_rows) + "\n", encoding="utf-8")

    local_rows = ["erDiagram", "    %% Complete physical Drift/SQLite v2 tables; no foreign keys."]
    for name, columns in local.items():
        entity = "".join(part.title() for part in name.split("_"))
        local_rows.append(f'    {entity}["{name}"] {{')
        for field, kind, key in columns:
            local_rows.append(f"        {kind_token(kind)} {field}{' ' + key if key else ''}")
        local_rows.append("    }")
    (OUT / "denge_yerel_veri_modeli_tam.mmd").write_text(
        "\n".join(local_rows) + "\n", encoding="utf-8"
    )


def cloud_poster(tables: dict[str, list[tuple[str, str, str]]]) -> None:
    base.W, base.H = 5200, 2720
    p = base.Poster()
    base.draw_header(
        p, "Denge | Bulut ER diyagramı - tam alanlar",
        "Migration SQL: public tablolarının bütün sütunları; auth.users yalnız ilgili alanlar",
    )
    p.card(2100, 230, 1000, 415, "auth.users", [
        ("id", "UUID", "PK"), ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ], dark=True)
    centers = []
    for index, name in enumerate(TABLE_NAMES):
        x = 95 + index * 1030
        centers.append(x + 485)
        p.card(x, 820, 970, 1535, name, tables[name])
    p.line([(2600, 645), (2600, 705)], width=7)
    p.line([(centers[0], 705), (centers[-1], 705)], width=7)
    for index, cx in enumerate(centers):
        p.line([(cx, 705), (cx, 820)], width=6)
        p.rect(cx - 315, 729, 630, 77, base.BG, radius=12)
        p.text(cx, 751, "user_id FK → auth.users.id PK", 27, base.GREEN, True, "center")
        p.text(cx, 784, "1 → 0..1" if index == 0 else "1 → 0..N", 27,
               base.MUTED, False, "center")
    p.text(100, 2450, "Beş gerçek FK: her uygulama tablosunun user_id alanı → auth.users.id; ON DELETE CASCADE", 34, base.GREEN, True)
    p.text(100, 2513, "PK: birincil anahtar   FK: yabancı anahtar   ?: NULL olabilir   HASH: düz parola değil", 31, base.MUTED)
    p.text(100, 2575, "water_logs: UNIQUE(user_id, date). food_log_entries.source_ref: TEXT; FK değil.", 31, base.MUTED)
    p.text(100, 2636, "auth.users Supabase tarafından yönetilir; bu diyagram onun tüm iç sütunlarını iddia etmez.", 29, base.MUTED)
    p.save("denge_bulut_er_tam")


def local_poster(tables: dict[str, list[tuple[str, str, str]]]) -> None:
    base.W, base.H = 5200, 2510
    p = base.Poster()
    base.draw_header(
        p, "Denge | Cihazdaki veri modeli - tam alanlar",
        "Drift/SQLite şema v2: beş tablonun bütün sütunları ve türleri",
    )
    p.rect(1520, 260, 2160, 200, base.PALE, stroke=base.GREEN, radius=30, width=4)
    p.text(1570, 322, "SharedPreferences (SQL tablosu değil)", 43, base.GREEN, True)
    p.text(1570, 390, "Profil, hedef, rıza, favori ve uygulama tercihleri", 31, base.MUTED)
    p.text(2600, 568, "Bu SQLite tablolarının arasında tanımlı yabancı anahtar yok", 36,
           base.GREEN, True, "center")
    for index, name in enumerate(("food_log_entries", "water_logs", "weight_entries", "custom_foods")):
        x = 100 + index * 1280
        p.card(x, 690, 1130, 1280, name, tables[name])
    p.card(1990, 2040, 1220, 300, "sync_state", tables["sync_state"],
           subtitle="Senkronizasyon imleci; kullanıcı verisi değil")
    p.text(100, 2440, "Yerel id: TEXT (UUID). Zaman: INTEGER (UTC ms). water_logs.date: UNIQUE. ? = NULL olabilir.",
           30, base.MUTED)
    p.save("denge_yerel_veri_modeli_tam")


def relationships_poster() -> None:
    """Distinguish physical foreign keys from application-level data flow."""
    base.W, base.H = 5200, 2860
    p = base.Poster()
    base.draw_header(
        p, "Denge | Tablo bağlantıları ve veri akışı",
        "Kaynak: Supabase migration SQL + uygulamanın kayıt ve hesaplama kodu",
    )

    p.text(105, 300, "1  GERÇEK SQL YABANCI ANAHTARLARI", 43, base.GREEN, True)
    p.text(105, 370, "Kaynak sütun (FK)", 31, base.MUTED, True)
    p.text(1770, 370, "Hedef sütun (PK)", 31, base.MUTED, True)
    p.text(3070, 370, "Çokluk / anlam", 31, base.MUTED, True)
    fk_rows = [
        ("profiles.user_id", "auth.users.id", "1 kullanıcı → 0..1 profil"),
        ("food_log_entries.user_id", "auth.users.id", "1 kullanıcı → 0..N yemek kaydı"),
        ("water_logs.user_id", "auth.users.id", "1 kullanıcı → 0..N günlük su kaydı"),
        ("weight_entries.user_id", "auth.users.id", "1 kullanıcı → 0..N kilo ölçümü"),
        ("custom_foods.user_id", "auth.users.id", "1 kullanıcı → 0..N özel yiyecek"),
    ]
    for index, (source, target, cardinality) in enumerate(fk_rows):
        y = 420 + 144 * index
        p.rect(95, y, 5005, 122, base.WHITE, stroke="#D4E3D8", radius=18, width=2)
        p.text(135, y + 61, source, 38, base.DARK, True)
        p.line([(1570, y + 61), (1680, y + 61)], width=5)
        p.text(1715, y + 61, target, 37, base.GREEN, True)
        p.text(3070, y + 61, cardinality, 35, base.DARK)
    p.text(105, 1195, "Her çocuk satır bir kullanıcıya aittir. Beş FK de ON DELETE CASCADE kullanır.",
           31, base.GREEN, True)
    p.text(105, 1247, "water_logs için ayrıca UNIQUE(user_id, date): kullanıcı başına günde en çok bir satır.",
           31, base.MUTED)

    p.text(105, 1360, "2  UYGULAMA VERİ AKIŞI — SQL FK DEĞİL", 43, base.GREEN, True)
    flow_rows = [
        (
            "custom_foods → food_log_entries",
            "Özel yiyecek günlüğe eklenince ad, marka, porsiyon ve besin değerleri kopyalanır.",
            "source='custom'; source_ref=custom_foods.id (TEXT). FK kısıtı yok.",
        ),
        (
            "Barkod → custom_foods / food_log_entries",
            "Önce custom_foods.barcode ile özel yiyecek aranır; bulunmazsa ürün çevrim içi sorgulanır.",
            "Kayıtta source='custom' + özel yiyecek id veya source='barcode' + barkod metni.",
        ),
        (
            "weight_entries.kg → profiles.weight_kg",
            "Kilo eklenince ölçüm kaydı açılır; güncel kilo ayrıca profil değerine yazılır.",
            "Uygulama kodu kopyalar; tablolar arasında FK veya SQL trigger bağlantısı yok.",
        ),
        (
            "profiles hedefleri + food_log_entries toplamları",
            "Ana sayfa günlük kalori ve makroları yemek kayıtlarından hesaplayıp hedeflerle karşılaştırır.",
            "Aynı kullanıcının verileri okunur; bu hesap için yeni bir tablo veya FK yok.",
        ),
    ]
    for index, (title, description, detail) in enumerate(flow_rows):
        y = 1420 + 290 * index
        p.rect(95, y, 5005, 257, base.WHITE, stroke="#B9D5C1", radius=20,
               width=3, dash=True)
        p.text(135, y + 51, title, 37, base.GREEN, True)
        p.text(135, y + 121, description, 31, base.DARK)
        p.text(135, y + 189, detail, 30, base.MUTED)

    p.text(105, 2652, "Düz yeşil bağ = veritabanı FK. Kesik kutu = uygulama düzeyinde kopyalama / okuma.",
           33, base.GREEN, True)
    p.text(105, 2720, "Yerel Drift tablolarında user_id ve tanımlı FK yok; profil cihazda SharedPreferences'ta tutulur.",
           31, base.MUTED)
    p.save("denge_iliskiler_ve_veri_akisi")


def write_pdf() -> None:
    pdf = pdf_canvas.Canvas(str(OUT / "Denge_ER_Tam_Alanlar.pdf"), pagesize=(2080, 1088),
                            pageCompression=1)
    pdf.setTitle("Denge - Tam Alanlı ER ve Tablo Bağlantıları")
    for stem, h in (("denge_bulut_er_tam", 2720),
                    ("denge_yerel_veri_modeli_tam", 2510),
                    ("denge_iliskiler_ve_veri_akisi", 2860)):
        pdf.setPageSize((2080, h * .4))
        pdf.drawImage(str(OUT / f"{stem}.png"), 0, 0, 2080, h*.4)
        pdf.showPage()
    pdf.save()


def main() -> None:
    base.verify_sources()
    cloud = cloud_columns()
    local = local_columns()
    OUT.mkdir(parents=True, exist_ok=True)
    mermaid(cloud, local)
    cloud_poster(cloud)
    local_poster(local)
    relationships_poster()
    write_pdf()
    print(OUT / "Denge_ER_Tam_Alanlar.pdf")


if __name__ == "__main__":
    main()
