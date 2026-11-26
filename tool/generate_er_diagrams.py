"""Generate the current Denge ER posters from the checked-in schemas.

Requires Pillow and ReportLab for PNG/PDF output. SVG and Mermaid remain
editable even when those optional packages are unavailable.
"""

from __future__ import annotations

import json
import re
from html import escape
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from reportlab.pdfgen import canvas as pdf_canvas


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "er"
W, H = 3400, 1800
BG = "#F5F8F4"
GREEN = "#1C7849"
DARK = "#15241C"
MUTED = "#52665A"
LINE = "#A4B8AA"
PALE = "#E5F3E9"
WHITE = "#FFFFFF"


def verify_sources() -> dict[str, list[str]]:
    """Fail if the overview no longer matches the actual checked-in schema."""
    schema = json.loads(
        (ROOT / "drift_schemas/app_database/drift_schema_v2.json").read_text(encoding="utf-8")
    )
    local = {
        item["data"]["name"]: [column["name"] for column in item["data"]["columns"]]
        for item in schema["entities"]
        if item["type"] == "table"
    }
    expected_counts = {
        "food_log_entries": 19,
        "water_logs": 8,
        "weight_entries": 9,
        "custom_foods": 15,
        "sync_state": 2,
    }
    assert {name: len(fields) for name, fields in local.items()} == expected_counts
    assert all(not item["references"] for item in schema["entities"] if item["type"] == "table")
    assert "user_id" not in {field for fields in local.values() for field in fields}

    sql = (ROOT / "supabase/migrations/20261007140000_initial_schema.sql").read_text(
        encoding="utf-8"
    )
    added = (ROOT / "supabase/migrations/20261008090000_profile_weight.sql").read_text(
        encoding="utf-8"
    )
    cloud_expected = {
        "food_log_entries": "id user_id created_at updated_at deleted_at server_updated_at date meal food_name brand serving_label amount kcal protein_g carbs_g fat_g source source_ref logged_at".split(),
        "water_logs": "id user_id created_at updated_at deleted_at server_updated_at date glasses".split(),
        "weight_entries": "id user_id created_at updated_at deleted_at server_updated_at date kg measured_at".split(),
        "custom_foods": "id user_id created_at updated_at deleted_at server_updated_at name brand serving_label kcal_per_serving protein_g carbs_g fat_g category barcode".split(),
        "profiles": "user_id created_at updated_at server_updated_at name email gender age height_cm activity_level weight_goal goal_weight_kg weekly_pace_kg calorie_goal protein_goal_g carbs_goal_g fat_goal_g allergies allergy_note consent_version consent_at".split(),
    }
    for name, expected_fields in cloud_expected.items():
        block = re.search(rf"create table public\.{name}\s*\((.*?)\n\);", sql, re.S | re.I)
        assert block, f"Missing cloud table: {name}"
        actual_fields = [
            match.group(1) for match in re.finditer(r"^  ([a-z_]+) ", block.group(1), re.M)
            if match.group(1) != "unique"
        ]
        assert actual_fields == expected_fields, f"Cloud columns changed in {name}"
        assert re.search(r"\buser_id uuid\b", block.group(1)), f"Missing {name}.user_id"
        assert re.search(r"references auth\.users \(id\) on delete cascade", block.group(1))
    assert "unique (user_id, date)" in sql
    assert "add column weight_kg" in added
    return local


FONT_DIR = Path("C:/Windows/Fonts")
REGULAR = FONT_DIR / "segoeui.ttf"
BOLD = FONT_DIR / "segoeuib.ttf"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = BOLD if bold else REGULAR
    return ImageFont.truetype(str(path), size)


class Poster:
    def __init__(self) -> None:
        self.image = Image.new("RGB", (W, H), BG)
        self.draw = ImageDraw.Draw(self.image)
        self.svg: list[str] = [
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
            f'<rect width="{W}" height="{H}" fill="{BG}"/>',
        ]

    def rect(self, x: int, y: int, w: int, h: int, fill: str, stroke: str | None = None,
             radius: int = 26, width: int = 2, dash: bool = False) -> None:
        self.draw.rounded_rectangle((x, y, x + w, y + h), radius=radius, fill=fill,
                                    outline=stroke, width=width)
        extra = f' stroke="{stroke}" stroke-width="{width}"' if stroke else ""
        if dash:
            extra += ' stroke-dasharray="18 12"'
        self.svg.append(
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" '
            f'fill="{fill}"{extra}/>'
        )

    def line(self, points: list[tuple[int, int]], color: str = GREEN, width: int = 6,
             dash: bool = False) -> None:
        self.draw.line(points, fill=color, width=width, joint="curve")
        pts = " ".join(f"{x},{y}" for x, y in points)
        extra = ' stroke-dasharray="18 12"' if dash else ""
        self.svg.append(
            f'<polyline points="{pts}" fill="none" stroke="{color}" '
            f'stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"{extra}/>'
        )

    def text(self, x: int, y: int, value: str, size: int, color: str = DARK,
             bold: bool = False, anchor: str = "left") -> None:
        f = font(size, bold)
        box = self.draw.textbbox((0, 0), value, font=f)
        text_w = box[2] - box[0]
        actual_x = x - text_w if anchor == "right" else (x - text_w // 2 if anchor == "center" else x)
        self.draw.text((actual_x, y - (box[3] - box[1]) // 2 - box[1]), value,
                       font=f, fill=color)
        svg_anchor = {"left": "start", "center": "middle", "right": "end"}[anchor]
        weight = "700" if bold else "400"
        self.svg.append(
            f'<text x="{x}" y="{y}" text-anchor="{svg_anchor}" dominant-baseline="middle" '
            f'font-family="Segoe UI,Arial,sans-serif" font-size="{size}" font-weight="{weight}" '
            f'fill="{color}">{escape(value)}</text>'
        )

    def card(self, x: int, y: int, w: int, h: int, title: str,
             fields: list[tuple[str, str, str]], *, dark: bool = False,
             subtitle: str | None = None) -> None:
        self.rect(x, y, w, h, WHITE, stroke="#D4E3D8", radius=28, width=3)
        self.rect(x, y, w, 100, DARK if dark else GREEN, radius=28)
        # A flat lower edge makes the header read as one table heading.
        self.rect(x, y + 58, w, 42, DARK if dark else GREEN, radius=0)
        self.text(x + 34, y + 49, title, 43, WHITE, True)
        row_y = y + 154
        if subtitle:
            self.text(x + 34, row_y - 22, subtitle, 27, MUTED)
            row_y += 32
        for name, kind, key in fields:
            display = f"{name}  [{key}]" if key else name
            self.text(x + 34, row_y, display, 30, DARK, key != "")
            self.text(x + w - 32, row_y, kind, 27, MUTED, anchor="right")
            row_y += 53

    def save(self, stem: str) -> None:
        self.svg.append("</svg>")
        (OUT / f"{stem}.svg").write_text("\n".join(self.svg), encoding="utf-8")
        self.image.save(OUT / f"{stem}.png", optimize=True)


def draw_header(p: Poster, title: str, subtitle: str) -> None:
    p.text(100, 110, title, 68, DARK, True)
    p.text(100, 185, subtitle, 34, MUTED)


def cloud_poster() -> None:
    p = Poster()
    draw_header(p, "Denge | Bulut ER diyagramı", "Uygulama migration şeması + Supabase Auth (seçilmiş alanlar)")
    # Representative fields from Supabase Auth's managed schema. This repo only
    # defines foreign keys to auth.users; it does not create the auth table.
    p.card(1325, 230, 750, 360, "auth.users", [
        ("id", "UUID", "PK"),
        ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ], dark=True)

    cards = [
        (100, "profiles", [
            ("user_id", "UUID", "PK/FK"), ("name", "TEXT", ""),
            ("email", "TEXT", ""), ("weight_kg", "DOUBLE PRECISION?", ""),
            ("weight_goal", "TEXT?", ""), ("calorie_goal", "INTEGER?", ""),
            ("allergies", "TEXT[]", ""), ("consent_version", "TEXT?", ""),
            ("updated_at", "BIGINT", ""), ("server_updated_at", "BIGINT", ""),
        ]),
        (740, "food_log_entries", [
            ("id", "UUID", "PK"), ("user_id", "UUID", "FK"),
            ("date", "TEXT", ""), ("meal", "TEXT", ""),
            ("food_name", "TEXT", ""), ("amount", "DOUBLE PRECISION", ""),
            ("kcal", "INTEGER", ""), ("source", "TEXT", ""),
            ("source_ref", "TEXT?", ""), ("deleted_at", "BIGINT?", ""),
        ]),
        (1380, "water_logs", [
            ("id", "UUID", "PK"), ("user_id", "UUID", "FK"),
            ("date", "TEXT", ""), ("glasses", "INTEGER", ""),
            ("updated_at", "BIGINT", ""), ("deleted_at", "BIGINT?", ""),
            ("server_updated_at", "BIGINT", ""),
        ]),
        (2020, "weight_entries", [
            ("id", "UUID", "PK"), ("user_id", "UUID", "FK"),
            ("date", "TEXT", ""), ("kg", "DOUBLE PRECISION", ""),
            ("measured_at", "BIGINT", ""), ("updated_at", "BIGINT", ""),
            ("deleted_at", "BIGINT?", ""),
        ]),
        (2660, "custom_foods", [
            ("id", "UUID", "PK"), ("user_id", "UUID", "FK"),
            ("name", "TEXT", ""), ("serving_label", "TEXT", ""),
            ("kcal_per_serving", "INTEGER", ""), ("category", "TEXT", ""),
            ("barcode", "TEXT?", ""), ("deleted_at", "BIGINT?", ""),
        ]),
    ]
    centers = [x + 270 for x, _, _ in cards]
    p.line([(1700, 590), (1700, 610)], width=7)
    p.line([(centers[0], 610), (centers[-1], 610)], width=7)
    for (x, title, fields), cx in zip(cards, centers):
        p.line([(cx, 610), (cx, 710)], width=6)
        p.text(cx + 60, 666, "0..1" if title == "profiles" else "0..N", 29, GREEN, True)
        p.card(x, 720, 540, 740, title, fields)

    p.text(100, 1552, "İlişki: child.user_id → auth.users.id  |  ON DELETE CASCADE", 34, GREEN, True)
    p.text(100, 1620, "PK = birincil anahtar    FK = yabancı anahtar    ? = NULL olabilir", 31, MUTED)
    p.text(100, 1680, "water_logs: UNIQUE(user_id, date). source_ref: metin alanı, FK değil.", 31, MUTED)
    p.text(100, 1740, "auth.users Supabase Auth tarafından yönetilir; encrypted_password düz şifre değil, şifre özetidir.", 28, MUTED)
    p.save("denge_bulut_er")


def local_poster() -> None:
    p = Poster()
    draw_header(p, "Denge | Cihazdaki veri modeli", "Drift / SQLite şema v2 ve SharedPreferences")
    p.rect(1010, 260, 1380, 230, PALE, stroke=GREEN, radius=28, width=4, dash=True)
    p.text(1060, 324, "SharedPreferences (SQL tablosu değil)", 44, GREEN, True)
    p.text(1060, 390, "Profil, hedefler, rızalar, favoriler ve görünüm ayarları", 32, MUTED)
    p.text(1700, 595, "SQLite tabloları arasında tanımlı yabancı anahtar yok", 37, GREEN, True, "center")
    cards = [
        (100, "food_log_entries", [
            ("id", "TEXT", "PK"), ("date", "TEXT", ""),
            ("meal", "TEXT", ""), ("food_name", "TEXT", ""),
            ("kcal", "INTEGER", ""), ("source_ref", "TEXT?", ""),
            ("logged_at", "INTEGER", ""),
        ]),
        (925, "water_logs", [
            ("id", "TEXT", "PK"), ("date", "TEXT", "UK"),
            ("glasses", "INTEGER", ""), ("updated_at", "INTEGER", ""),
            ("synced_at", "INTEGER?", ""),
        ]),
        (1750, "weight_entries", [
            ("id", "TEXT", "PK"), ("date", "TEXT", ""),
            ("kg", "REAL", ""), ("measured_at", "INTEGER", ""),
            ("deleted_at", "INTEGER?", ""),
        ]),
        (2575, "custom_foods", [
            ("id", "TEXT", "PK"), ("name", "TEXT", ""),
            ("kcal_per_serving", "INTEGER", ""), ("category", "TEXT", ""),
            ("barcode", "TEXT?", ""),
        ]),
    ]
    for x, title, fields in cards:
        p.card(x, 700, 725, 575, title, fields)
    p.card(1250, 1330, 900, 300, "sync_state", [
        ("entity", "TEXT", "PK"), ("pulled_until", "INTEGER", ""),
    ], subtitle="Çekme imleci için hazırlık; B5 henüz uygulanmadı")
    p.text(100, 1705, "Dört kullanıcı tablosunda ortak alanlar: id, created_at, updated_at, deleted_at?, synced_at?, server_updated_at?", 30, MUTED)
    p.text(100, 1750, "Görselde temel alanlar yer alır; tam sütun listesi ER_DIYAGRAMI.md dosyasındadır.", 28, MUTED)
    p.save("denge_yerel_veri_modeli")


def write_mermaid(local: dict[str, list[str]]) -> None:
    cloud = """erDiagram
    direction LR
    AuthUsers["auth.users"] {
        uuid id PK
        varchar_255 email
        varchar_255 encrypted_password "password hash, not plaintext"
        timestamptz created_at
    }
    Profiles["public.profiles"] {
        uuid user_id PK, FK
        bigint created_at
        bigint updated_at
        bigint server_updated_at
        text name
        text email
        double_precision weight_kg
        integer calorie_goal
    }
    FoodLogEntries["public.food_log_entries"] {
        uuid id PK
        uuid user_id FK
        text date
        text meal
        text food_name
        integer kcal
        text source
        text source_ref
        bigint deleted_at
    }
    WaterLogs["public.water_logs"] {
        uuid id PK
        uuid user_id FK
        text date "unique with user_id"
        integer glasses
        bigint deleted_at
        bigint server_updated_at
    }
    WeightEntries["public.weight_entries"] {
        uuid id PK
        uuid user_id FK
        text date
        double_precision kg
        bigint measured_at
        bigint deleted_at
    }
    CustomFoods["public.custom_foods"] {
        uuid id PK
        uuid user_id FK
        text name
        integer kcal_per_serving
        text category
        text barcode
        bigint deleted_at
    }
    AuthUsers ||--o| Profiles : "has"
    AuthUsers ||--o{ FoodLogEntries : "owns"
    AuthUsers ||--o{ WaterLogs : "owns"
    AuthUsers ||--o{ WeightEntries : "owns"
    AuthUsers ||--o{ CustomFoods : "owns"
"""
    (OUT / "denge_bulut_er.mmd").write_text(cloud, encoding="utf-8")
    rows = ["erDiagram", "    %% Physical SQLite schema v2: no foreign keys."]
    for name, fields in local.items():
        entity = "".join(piece.capitalize() for piece in name.split("_"))
        rows.append(f'    {entity}["{name}"] {{')
        for field in fields:
            kind = "int" if field.endswith("_at") or field in ("glasses", "kcal", "kcal_per_serving", "pulled_until") else "text"
            if field in ("amount", "kg", "protein_g", "carbs_g", "fat_g"):
                kind = "float"
            key = " PK" if field == ("entity" if name == "sync_state" else "id") else ""
            if name == "water_logs" and field == "date":
                key = " UK"
            rows.append(f"        {kind} {field}{key}")
        rows.append("    }")
    (OUT / "denge_yerel_veri_modeli.mmd").write_text("\n".join(rows) + "\n", encoding="utf-8")


def write_pdf() -> None:
    pdf_path = OUT / "Denge_ER_Diyagrami.pdf"
    # Match the poster's aspect ratio for full-screen presentation.
    page_w, page_h = 1224, 648
    pdf = pdf_canvas.Canvas(str(pdf_path), pagesize=(page_w, page_h), pageCompression=1)
    pdf.setTitle("Denge - Güncel ER Diyagramı")
    for stem in ("denge_bulut_er", "denge_yerel_veri_modeli"):
        image_path = OUT / f"{stem}.png"
        pdf.drawImage(str(image_path), 0, 0, page_w, page_h)
        pdf.showPage()
    pdf.save()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    local = verify_sources()
    write_mermaid(local)
    cloud_poster()
    local_poster()
    write_pdf()
    print(f"Generated ER diagrams in {OUT}")


if __name__ == "__main__":
    main()
