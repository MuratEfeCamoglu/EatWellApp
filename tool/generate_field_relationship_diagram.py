"""Draw column-to-column cloud relationships from the checked-in SQL schema.

Solid connectors are actual PostgreSQL foreign keys. The dashed connector is
an application convention, not a database constraint. This intentionally
keeps code-only recipes, catalog items and local sync_state out of the cloud
ER diagram.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.pdfgen import canvas as pdf_canvas

import generate_er_diagrams as base
from generate_full_er_diagrams import TABLE_NAMES, cloud_columns


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "er"
STEM = "denge_alan_baglantilari"


def dot(p: base.Poster, x: int, y: int, color: str, radius: int = 10) -> None:
    p.draw.ellipse((x-radius, y-radius, x+radius, y+radius), fill=base.WHITE,
                   outline=color, width=4)
    p.svg.append(
        f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{base.WHITE}" '
        f'stroke="{color}" stroke-width="4"/>'
    )


def dashed(p: base.Poster, points: list[tuple[int, int]], color: str,
           width: int = 6, dash: int = 24, gap: int = 16) -> None:
    """Use the same dash pattern in the PNG and editable SVG."""
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        assert x1 == x2 or y1 == y2
        length = abs(x2-x1) + abs(y2-y1)
        if not length:
            continue
        dx = (x2-x1)/length
        dy = (y2-y1)/length
        cursor = 0
        while cursor < length:
            end = min(cursor+dash, length)
            p.draw.line((round(x1+dx*cursor), round(y1+dy*cursor),
                         round(x1+dx*end), round(y1+dy*end)),
                        fill=color, width=width)
            cursor += dash+gap
    sequence = " ".join(f"{x},{y}" for x, y in points)
    p.svg.append(
        f'<polyline points="{sequence}" fill="none" stroke="{color}" '
        f'stroke-width="{width}" stroke-dasharray="{dash} {gap}" '
        'stroke-linejoin="round"/>'
    )


def generate() -> Path:
    base.verify_sources()
    tables = cloud_columns()
    # Guard the exact relationships shown by this drawing.
    sql = (ROOT / "supabase" / "migrations" /
           "20261007140000_initial_schema.sql").read_text(encoding="utf-8")
    assert sql.count("references auth.users (id) on delete cascade") == 5
    assert "unique (user_id, date)" in sql
    assert all(any(field == "user_id" and "FK" in key
                   for field, _, key in tables[name]) for name in TABLE_NAMES)
    assert any(field == "source_ref" and "?" in kind and not key
               for field, kind, key in tables["food_log_entries"])

    base.W, base.H = 5200, 2880
    p = base.Poster()
    p.text(95, 100, "Denge | Alan düzeyinde tablo bağlantıları", 69, base.DARK, True)
    p.text(95, 180, "Gerçek Supabase PostgreSQL şeması · Her uygulama sütunu görünür", 36,
           base.MUTED)

    p.card(2100, 260, 1000, 390, "auth.users", [
        ("id", "UUID", "PK"), ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ], dark=True)
    p.text(3310, 350, "Supabase Auth yönetir", 31, base.MUTED)
    p.text(3310, 402, "Bu kutuda seçili alanlar vardır", 28, base.MUTED)

    cards: dict[str, tuple[int, int, int, int]] = {}
    card_y, card_w, card_h = 850, 950, 1545
    for i, name in enumerate(TABLE_NAMES):
        cards[name] = (95+i*1030, card_y, card_w, card_h)

    # Auth's id row (not merely its table header) feeds a single shared bus.
    auth_id = (3100, 414)
    bus_y = 745
    branch_xs = [cards[name][0]-25 for name in TABLE_NAMES]
    p.line([auth_id, (3160, auth_id[1]), (3160, bus_y)], width=7)
    p.line([(branch_xs[0], bus_y), (branch_xs[-1], bus_y)], width=7)
    for name, branch_x in zip(TABLE_NAMES, branch_xs):
        x, y, _, _ = cards[name]
        index = next(i for i, (field, _, _) in enumerate(tables[name])
                     if field == "user_id")
        field_y = y + 154 + index*53
        p.line([(branch_x, bus_y), (branch_x, field_y), (x, field_y)], width=6)

    for name in TABLE_NAMES:
        x, y, w, h = cards[name]
        p.card(x, y, w, h, f"public.{name}", tables[name])
        index = next(i for i, (field, _, _) in enumerate(tables[name])
                     if field == "user_id")
        dot(p, x, y+154+index*53, base.GREEN)
    dot(p, *auth_id, base.GREEN)

    p.rect(95, 2445, 5005, 355, base.WHITE, stroke="#D4E3D8", radius=25, width=3)
    p.text(140, 2505, "İlişki anahtarı", 37, base.GREEN, True)
    p.line([(630, 2506), (810, 2506)], width=7)
    p.text(845, 2506, "5 gerçek FK: çocuk.user_id → auth.users.id", 31, base.DARK)
    p.text(140, 2577, "profiles: 1 kullanıcı → 0..1 profil", 31, base.DARK)
    p.text(1720, 2577, "Diğer 4 tablo: 1 kullanıcı → 0..N kayıt", 31, base.DARK)
    p.text(140, 2652, "Tüm FK'ler ON DELETE CASCADE; water_logs ayrıca UNIQUE(user_id, date).", 30,
           base.MUTED)
    p.text(140, 2725, "PK: birincil anahtar   FK: yabancı anahtar   ?: NULL olabilir   HASH: parola özeti", 29,
           base.MUTED)
    p.save(STEM)

    # A second view explains the attractive but non-relational links in the
    # team's draft. Keeping it apart prevents those links being read as FKs.
    base.W, base.H = 5200, 2780
    logical = base.Poster()
    logical.text(95, 100, "Denge | Kod ve depolama arasındaki eşleşmeler", 68,
                 base.DARK, True)
    logical.text(95, 180, "Kesik çizgiler veri kopyası veya isim eşleşmesidir; SQL yabancı anahtarı değildir", 35,
                 base.MUTED)

    flows = [
        (
            "public.custom_foods", "id · UUID (PK)",
            "Kullanıcının oluşturduğu yiyeceğin kimliği",
            "public.food_log_entries", "source_ref · TEXT?",
            "Yalnız source='custom' iken UUID metni yazılır",
            "koşullu kimlik kopyası",
        ),
        (
            "FoodCategory (Dart enum)", "name · string değer",
            "Kodda tanımlı 12 kategori; SQL tablosu değil",
            "public.custom_foods", "category · TEXT",
            "Enum adı metin olarak saklanır",
            "kategori adı",
        ),
        (
            "Recipe (Dart statik liste)", "title · string değer",
            "lib/data/recipes.dart içinde tanımlı",
            "SharedPreferences", "favorite_recipes · StringList",
            "Favoriler tarif başlıklarıyla tutulur",
            "başlık eşleşmesi",
        ),
        (
            "FoodItem / Recipe (Dart)", "ad · porsiyon · besin değerleri",
            "Katalog veya tariften seçilen anlık veri",
            "public.food_log_entries", "food_name · serving_label · kcal · makrolar",
            "Değerler kayıt anında kopyalanır; tarif FK'si yok",
            "günlük anlık görüntüsü",
        ),
        (
            "SharedPreferences", "profil · hedefler · alerjenler",
            "Cihazda anahtar-değer verisi; SQL tablosu değil",
            "public.profiles", "name · goals · allergies · consent",
            "Bulut izniyle profil senkronizasyonu yapılır",
            "profil kopyası",
        ),
    ]
    for i, (left_title, left_field, left_detail, right_title, right_field,
            right_detail, label) in enumerate(flows):
        y = 340 + i*450
        for x, title, field, detail in ((95, left_title, left_field, left_detail),
                                         (3425, right_title, right_field, right_detail)):
            logical.rect(x, y, 1680, 325, base.WHITE, stroke="#CCDCD0",
                         radius=26, width=3)
            logical.text(x+40, y+65, title, 42, base.GREEN, True)
            logical.text(x+40, y+145, field, 36, base.DARK, True)
            logical.text(x+40, y+235, detail, 27, base.MUTED)
        line_y = y+147
        dashed(logical, [(1775, line_y), (3425, line_y)], "#A96536", width=6)
        dot(logical, 1775, line_y, "#A96536", 9)
        dot(logical, 3425, line_y, "#A96536", 9)
        logical.rect(2210, y+45, 770, 72, base.BG, radius=10)
        logical.text(2595, y+81, label, 30, "#895332", True, "center")
    logical.text(100, 2660, "Yerel SQLite tablolarında user_id veya tanımlı FK yok; sync_state yalnız cihazdaki çekme imlecidir.",
                 31, base.MUTED)
    logical.save(f"{STEM}_mantiksal")

    pdf_path = OUT / f"Denge_Alan_Duzeyinde_Tablo_Baglantilari.pdf"
    pdf = pdf_canvas.Canvas(str(pdf_path), pagesize=(2080, 1152), pageCompression=1)
    pdf.setTitle("Denge - Alan Duzeyinde Tablo Baglantilari")
    pdf.drawImage(str(OUT / f"{STEM}.png"), 0, 0, 2080, 1152)
    pdf.showPage()
    pdf.setPageSize((2080, 1112))
    pdf.drawImage(str(OUT / f"{STEM}_mantiksal.png"), 0, 0, 2080, 1112)
    pdf.showPage()
    pdf.save()
    return pdf_path


if __name__ == "__main__":
    print(generate())
