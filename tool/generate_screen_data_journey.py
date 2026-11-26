"""Generate a left-to-right screen journey linked to the checked-in data model.

Page one follows the twelve presentation mockups and displays every app-owned
cloud column. The next pages enlarge the cloud and local schemas and trace
which later screens read the saved values. The map distinguishes on-device
storage, conditional cloud copies, and code-only sources without inventing FKs.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.pdfgen import canvas as pdf_canvas

import generate_er_diagrams as base
from generate_full_er_diagrams import (
    TABLE_NAMES, cloud_columns, cloud_poster as full_cloud_poster, local_columns,
)
from generate_screen_er_mapping import SCREENS


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "er"
STEM = "denge_ekrandan_tabloya_akis"
PDF_NAME = "Denge_Ekrandan_Tabloya_Kullanici_Akisi.pdf"
COPPER = "#A96536"
BLUE = "#376A9A"
BORDER = "#CCDCD0"


def arrow(p: base.Poster, start: tuple[int, int], end: tuple[int, int],
          color: str = base.GREEN, width: int = 7) -> None:
    assert start[1] == end[1] and start[0] < end[0]
    p.line([start, (end[0]-20, end[1])], color=color, width=width)
    x, y = end
    p.draw.polygon([(x, y), (x-28, y-17), (x-28, y+17)], fill=color)
    p.svg.append(f'<polygon points="{x},{y} {x-28},{y-17} {x-28},{y+17}" fill="{color}"/>')


def route(p: base.Poster, points: list[tuple[int, int]], color: str = BLUE) -> None:
    """Draw a screen-level navigation connector with a directional tip."""
    p.line(points[:-1] + [points[-1]], color=color, width=7)
    (x0, y0), (x, y) = points[-2:]
    if x > x0:
        tip = [(x, y), (x-28, y-17), (x-28, y+17)]
    elif y > y0:
        tip = [(x, y), (x-17, y-28), (x+17, y-28)]
    else:
        raise AssertionError("Route must end to the right or downward")
    p.draw.polygon(tip, fill=color)
    sequence = " ".join(f"{px},{py}" for px, py in tip)
    p.svg.append(f'<polygon points="{sequence}" fill="{color}"/>')


def card(p: base.Poster, x: int, y: int, w: int, h: int, number: str,
         title: str, lines: list[str], *, color: str = base.GREEN) -> None:
    p.rect(x, y, w, h, base.WHITE, stroke=BORDER, radius=24, width=3)
    p.rect(x, y, w, 88, color, radius=24)
    p.rect(x, y+55, w, 33, color, radius=0)
    p.text(x+28, y+44, f"{number}  {title}", 39, base.WHITE, True)
    for i, line in enumerate(lines):
        p.text(x+31, y+151+i*55, line, 29, base.DARK,
               line.startswith(("YAZ", "OKU", "AUTH")))


def stage(p: base.Poster, x: int, title: str, subtitle: str) -> None:
    p.rect(x, 275, 1100, 124, base.PALE, radius=22)
    p.text(x+27, 313, title, 39, base.GREEN, True)
    p.text(x+27, 364, subtitle, 27, base.MUTED)


def overview(cloud: dict[str, list[tuple[str, str, str]]]) -> None:
    base.W, base.H = 7600, 4980
    p = base.Poster()
    p.text(80, 105, "Denge | İlk girişten son ekrana veri yolu", 79,
           base.DARK, True)
    p.text(80, 194,
           "12 mockup · Soldan sağa kullanıcı akışı · Her kartta gerçek veri kaynağı ve işlem",
           38, base.MUTED)
    xs = [75+i*1250 for i in range(6)]
    stages = [
        ("1  BAŞLANGIÇ", "Karşılama ve hesap"),
        ("2  KURULUM", "Hedefler ve ilk ölçüm"),
        ("3  GÜNLÜK", "Ana sayfa ve kayıtlar"),
        ("4  YİYECEK SEÇİMİ", "Birbirine alternatif yollar"),
        ("5  KAYDET", "Porsiyon ve öğün"),
        ("6  SONUÇ", "İlerleme ve profil"),
    ]
    for x, (title, subtitle) in zip(xs, stages):
        stage(p, x, title, subtitle)
    for x in xs[:-1]:
        arrow(p, (x+1109, 337), (x+1245, 337), BLUE, 7)

    # One concrete journey uses the barcode branch. These connectors end at
    # screen cards; the other food choices are explicitly marked as options.
    routes = [
        [(625, 895), (625, 1010)],                 # welcome -> signup
        [(1175, 1170), (1325, 1170)],              # signup -> goals
        [(2425, 930), (2575, 930)],                # goals -> home
        [(3125, 990), (3125, 1100)],               # home -> diary
        [(3675, 1290), (3750, 1290), (3750, 670), (3825, 670)],
        [(4375, 860), (4375, 940)],                # search -> barcode
        [(4925, 1160), (5075, 1160)],             # barcode -> portion
        [(6175, 1210), (6250, 1210), (6250, 870), (6325, 870)],
        [(6875, 1060), (6875, 1180)],             # progress -> profile
    ]
    for path in routes:
        route(p, path)

    w = 1100
    card(p, xs[0], 520, w, 375, "01", "Karşılama", [
        "Tanıtım ve kayıt yönlendirmesi",
        "SQL tablosu / kullanıcı satırı yok",
        "Sonraki adım: kayıt veya giriş",
    ])
    card(p, xs[0], 1010, w, 505, "02", "Kayıt + alerjen", [
        "AUTH: e-posta, kimlik ve parola özeti",
        "YAZ yerel profil: ad, alerjen, rıza",
        "BULUT*: profiles.name / allergies",
        "BAĞ: auth.users.id → profiles.user_id",
        "* Bulut izni verilirse kopyalanır",
    ])
    card(p, xs[1], 710, w, 560, "03", "Hedef belirleme", [
        "YAZ profil: weight_goal",
        "YAZ: goal_weight_kg / weekly_pace_kg",
        "YAZ: calorie_goal / makro hedefleri",
        "YAZ yerel weight_entries: ilk kilo",
        "BULUT*: profiles + weight_entries",
    ])
    card(p, xs[2], 540, w, 450, "04", "Ana sayfa", [
        "OKU profil: ad ve hedefler",
        "OKU food_log_entries: günlük toplam",
        "OKU/YAZ water_logs: bardak sayısı",
        "Seri kayıtlardan hesaplanır",
    ])
    card(p, xs[2], 1100, w, 450, "05", "Beslenme günlüğü", [
        "OKU/YAZ food_log_entries",
        "date / meal / food_name / amount",
        "kcal / protein_g / carbs_g / fat_g",
        "OKU profil: calorie_goal",
    ])
    card(p, xs[3], 460, w, 400, "10", "Yiyecek arama", [
        "OKU kod içi yiyecek kataloğu",
        "OKU custom_foods: kendi yiyecekleri",
        "Hızlı ekle → food_log_entries",
    ])
    card(p, xs[3], 940, w, 400, "11", "Barkod okuma", [
        "OKU custom_foods.barcode",
        "OKU örnek katalog / Open Food Facts",
        "Tarama tek başına kayıt oluşturmaz",
    ])
    card(p, xs[3], 1420, w, 400, "06", "Özel yiyecek", [
        "YAZ custom_foods: ad / porsiyon",
        "YAZ: kalori / makrolar / kategori",
        "Günlüğe eklenirse ayrı kayıt oluşur",
    ])
    card(p, xs[3], 1900, w, 400, "07", "Tarif detayı", [
        "OKU kod içi tarif listesi",
        "YAZ favori: SharedPreferences",
        "Ekle → food_log_entries (recipe)",
    ])
    card(p, xs[4], 1060, w, 520, "12", "Porsiyon + öğün", [
        "YAZ food_log_entries.date / meal",
        "YAZ: food_name / serving_label",
        "YAZ: amount / kcal / makrolar",
        "Barkod: source='barcode'",
        "source_ref=barkod; FK değildir",
    ])
    card(p, xs[5], 610, w, 450, "08", "İlerleme", [
        "OKU weight_entries: kilo grafiği",
        "OKU profil: hedef kilo",
        "OKU water_logs / food_log_entries",
        "Yüzde ve seri hesaplanan değer",
    ])
    card(p, xs[5], 1180, w, 450, "09", "Profil", [
        "OKU profil: ad / e-posta / hedef",
        "OKU weight_entries: geçmiş",
        "Ayarlar: SharedPreferences",
        "Rozetler kayıtlardan hesaplanır",
    ])

    p.text(80, 2430, "Ekranların bağlandığı tam bulut tabloları", 60, base.DARK, True)
    p.text(80, 2500, "Beş public tablonun tüm sütunları ve SQL türleri; auth.users Supabase tarafından yönetilir.",
           34, base.MUTED)
    p.card(75, 2580, 1100, 425, "auth.users (seçili)", [
        ("id", "UUID", "PK"),
        ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ], dark=True)
    p.text(1325, 2650, "Auth iç şemasının tamamı bu repoda tanımlı değil.",
           31, base.MUTED)
    p.text(1325, 2720, "Uygulamanın oluşturduğu beş public tablo aşağıda eksiksizdir.",
           31, base.MUTED)

    # Start precisely at the auth.users.id row; terminate each branch at the
    # corresponding child.user_id row, as the migration's FK clauses specify.
    p.line([(1175, 2734), (1220, 2734), (1220, 3050)], width=7)
    table_xs = [1325+i*1250 for i in range(5)]
    branch_xs = [x-26 for x in table_xs]
    p.line([(1220, 3050), (branch_xs[-1], 3050)], width=7)
    for name, x, branch_x in zip(TABLE_NAMES, table_xs, branch_xs):
        fk_index = next(i for i, (field, _, _) in enumerate(cloud[name])
                        if field == "user_id")
        fk_y = 3110+154+fk_index*53
        p.line([(branch_x, 3050), (branch_x, fk_y), (x, fk_y)], width=6)
    for name, x in zip(TABLE_NAMES, table_xs):
        p.card(x, 3110, 1100, 1360, f"public.{name}", cloud[name])

    p.rect(80, 4540, 7440, 355, base.WHITE, stroke=BORDER, radius=28, width=3)
    p.text(125, 4600, "Bağlantıları böyle oku", 42, base.GREEN, True)
    p.text(125, 4670, "GERÇEK FK: auth.users.id → her public tablonun user_id alanı (5 ayrı FK).",
           32, base.GREEN, True)
    p.text(125, 4740, "MANTIKSAL: custom_foods.id → food_log_entries.source_ref yalnız source='custom' iken; FK değildir.",
           31, COPPER)
    p.text(125, 4810, "02 birleşik mockup; çalışan uygulamada kayıt, bulut izni ve sağlık rızası ayrı ekranlardır.",
           30, base.MUTED)
    p.text(125, 4870, "Bulut kopyası izne bağlıdır. Hesapsız kullanımda auth.users satırı oluşmaz.",
           29, base.MUTED)
    p.save(STEM)


def local_tables(local: dict[str, list[tuple[str, str, str]]]) -> None:
    """Show every physical on-device column without inventing a user FK."""
    base.W, base.H = 5200, 2510
    p = base.Poster()
    p.text(80, 105, "Denge | Cihazdaki tam SQLite tabloları", 76,
           base.DARK, True)
    p.text(80, 195,
           "Drift şema v2 · Tüm sütunlar ve türler · Yerel SQL tabloları arasında tanımlı FK yok",
           37, base.MUTED)
    names = ("food_log_entries", "water_logs", "weight_entries", "custom_foods", "sync_state")
    usage = (
        "Ekran: 04, 05, 06, 07, 10, 12",
        "Ekran: 04, 08",
        "Ekran: 03, 08, 09",
        "Ekran: 06, 10, 11",
        "Senkronizasyon altyapısı",
    )
    for i, (name, screens) in enumerate(zip(names, usage)):
        x = 75+i*1030
        p.card(x, 355, 970, 1720, name, local[name])
        p.text(x+25, 2130, screens, 28, base.GREEN, True)
    p.rect(80, 2210, 5035, 245, base.WHITE, stroke=BORDER, radius=25, width=3)
    p.text(125, 2275, "Profil, hedefler, alerjenler ve izinler SharedPreferences içindedir; yerel profiles SQL tablosu yok.",
           29, base.DARK)
    p.text(125, 2355, "id: TEXT UUID; zaman: INTEGER UTC milisaniye; water_logs.date: UNIQUE.",
           30, base.MUTED)
    p.save(f"{STEM}_yerel_tablolar")


MATRIX_COLUMNS = (
    "auth.users", "profiles¹", "food_log_entries", "water_logs",
    "weight_entries", "custom_foods", "Kod / tercihler",
)

# Each cell: operation, then the concrete columns (or a clearly identified
# non-SQL source). Empty cells mean the screen does not use that source.
MATRIX_ROWS = (
    ("01 Karşılama", {}),
    ("02 Kayıt + alerjen", {
        0: ("YAZ", "email, parola", "Şifre özetini Auth tutar"),
        1: ("YAZ*", "name, email, allergies", "allergy_note, consent_version, consent_at"),
    }),
    ("03 Hedef belirleme", {
        1: ("YAZ*", "weight_goal, goal_weight_kg", "weekly_pace_kg, calorie_goal + makro hedefleri"),
        4: ("YAZ", "date, kg, measured_at", "İlk ölçüm"),
    }),
    ("04 Ana sayfa", {
        1: ("OKU", "name, calorie_goal", "makro hedefleri"),
        2: ("OKU", "date, kcal, protein_g", "carbs_g, fat_g"),
        3: ("OKU/YAZ", "date, glasses", "Su kartı"),
    }),
    ("05 Beslenme günlüğü", {
        1: ("OKU", "calorie_goal", "Günlük hedef"),
        2: ("OKU/YAZ", "date, meal, food_name", "amount, kcal, makrolar"),
    }),
    ("06 Özel yiyecek", {
        2: ("SONRA", "source='custom', source_ref=id", "Yalnızca günlüğe eklenirse"),
        5: ("YAZ", "name, brand, serving_label", "kcal_per_serving, protein_g, carbs_g, fat_g, category"),
        6: ("KOD", "FoodCategory enum", "SQL tablosu değil"),
    }),
    ("07 Tarif detayı", {
        2: ("YAZ", "source='recipe'", "ad, porsiyon, besinler"),
        6: ("KOD/PREF", "Recipe: statik liste", "Favori: SharedPreferences"),
    }),
    ("08 İlerleme", {
        1: ("OKU", "goal_weight_kg", "Hedef"),
        2: ("OKU", "date", "Seri hesabı"),
        3: ("OKU", "glasses", "Su ilerlemesi"),
        4: ("OKU", "date, kg, measured_at", "Kilo grafiği"),
    }),
    ("09 Profil", {
        0: ("OKU", "Oturum / e-posta", "Auth tarafından yönetilir"),
        1: ("OKU", "name, email", "weight_kg, hedefler"),
        2: ("OKU", "date", "Seri / rozet hesabı"),
        3: ("OKU", "glasses", "İstatistik"),
        4: ("OKU", "date, kg", "Ölçüm geçmişi"),
        6: ("PREF", "Ayarlar", "SharedPreferences"),
    }),
    ("10 Yiyecek arama", {
        2: ("EKLERSE", "Hızlı ekleme", "source, source_ref"),
        5: ("OKU", "name, brand, category", "Besin değerleri"),
        6: ("KOD", "Hazır katalog", "SQL tablosu değil"),
    }),
    ("11 Barkod okuma", {
        5: ("OKU", "barcode", "Kayıtlı özel ürün"),
        6: ("KOD/HARİCİ", "Örnek katalog / OFF", "Tarama kayıt yazmaz"),
    }),
    ("12 Porsiyon + öğün", {
        2: ("YAZ", "date, meal, food_name", "amount, kcal, source_ref"),
        6: ("BELLEK", "Barkod sonucu", "Eklemede satır oluşur"),
    }),
)


def mapping_matrix(first: int, last: int, page_number: int) -> None:
    """Give every mockup a direct left-to-right screen → table reading row."""
    base.W, base.H = 7600, 3100
    p = base.Poster()
    p.text(80, 105, f"Denge | Ekran → tablo eşleştirmesi ({first:02d}-{last:02d})",
           74, base.DARK, True)
    p.text(80, 190, "Satırı soldan sağa oku: ekrandaki işlem → kullanılan gerçek tablo ve alanlar", 36,
           base.MUTED)
    column_xs = [1160+i*900 for i in range(7)]
    p.rect(80, 305, 1050, 125, base.DARK, radius=19)
    p.text(110, 367, "MOCKUP / EKRAN", 35, base.WHITE, True)
    for x, heading in zip(column_xs, MATRIX_COLUMNS):
        p.rect(x, 305, 880, 125, base.GREEN, radius=19)
        p.text(x+27, 367, heading, 32, base.WHITE, True)

    for row_index, (name, cells) in enumerate(MATRIX_ROWS[first-1:last]):
        y = 485+row_index*365
        p.rect(80, y, 1050, 330, base.WHITE, stroke=BORDER, radius=20, width=3)
        p.text(112, y+88, name, 38, base.DARK, True)
        p.text(112, y+168, "→ sağdaki ilgili kaynaklar", 28, base.MUTED)
        arrow(p, (1128, y+165), (1152, y+165), BLUE, 4)
        for index, x in enumerate(column_xs):
            value = cells.get(index)
            p.rect(x, y, 880, 330, base.WHITE,
                   stroke=base.GREEN if value else BORDER, radius=20,
                   width=4 if value else 2)
            if value is None:
                p.text(x+440, y+165, "—", 33, "#A5B5AA", anchor="center")
                continue
            operation, line1, line2 = value
            color = (BLUE if operation.startswith("OKU") else
                     COPPER if operation in ("KOD", "KOD/PREF", "KOD/HARİCİ", "PREF", "BELLEK")
                     else base.GREEN)
            p.text(x+26, y+78, operation, 37, color, True)
            p.text(x+26, y+166, line1, 28, base.DARK)
            p.text(x+26, y+228, line2, 27, base.MUTED)

    p.rect(80, 2750, 7440, 260, base.WHITE, stroke=BORDER, radius=24, width=3)
    p.text(120, 2810, "¹ Profil cihazda SharedPreferences; profiles bulut kopyasıdır ve izin gerektirir.",
           31, base.DARK)
    p.text(120, 2880, "Diğer kullanıcı tabloları önce yerel SQLite'a yazılır; buluta gönderme giriş ve izne bağlıdır.",
           30, base.MUTED)
    p.text(120, 2950, "YAZ* = yerel profil yazımı + izinli bulut kopyası. Boş hücre o ekranın tabloyu kullanmadığını belirtir.",
           30, base.MUTED)
    p.save(f"{STEM}_matris_{page_number}")


def trace_card(p: base.Poster, x: int, y: int, w: int, h: int,
               label: str, lines: list[str], color: str) -> None:
    p.rect(x, y, w, h, base.WHITE, stroke=BORDER, radius=25, width=3)
    p.rect(x, y, w, 80, color, radius=25)
    p.rect(x, y+47, w, 33, color, radius=0)
    p.text(x+34, y+40, label, 39, base.WHITE, True)
    for i, line in enumerate(lines):
        p.text(x+35, y+145+i*62, line, 31, base.DARK)


def traces() -> None:
    base.W, base.H = 7600, 3630
    p = base.Poster()
    p.text(80, 100, "Denge | Bir veri nereye yazılır, nerede okunur?", 75,
           base.DARK, True)
    p.text(80, 188, "Soldan sağa: ekran → saklandığı yer → veriyi kullanan ekranlar", 38,
           base.MUTED)
    rows = [
        ("1  HESAP VE KİŞİSELLEŞTİRME", 330, (
            ("02 Kayıt", ["Ad, e-posta, parola", "Alerjen ve sağlık rızası", "Önce yerel profil / Auth"], BLUE),
            ("auth.users → profiles", ["auth.users.id → profiles.user_id", "name, email, allergies", "consent_version / consent_at*"], base.GREEN),
            ("04 Ana sayfa / 09 Profil", ["İsim ve hedefleri okur", "Alerjenler profil verisidir", "* Bulut kopyası izne bağlı"], COPPER),
        )),
        ("2  HEDEF VE ÖLÇÜM", 980, (
            ("03 Hedef belirleme", ["Yön, hedef kilo, tempo", "Kalori ve makro hesabı", "İlk kilo ölçümü"], BLUE),
            ("profil + weight_entries", ["Hedefler: profil alanları", "Kilo: date / kg / measured_at", "İki tablo arasında FK yok"], base.GREEN),
            ("04 / 08 / 09", ["Ana: kalori hedefini okur", "İlerleme: grafiği hesaplar", "Profil: hedef ve geçmiş"], COPPER),
        )),
        ("3  YİYECEKTEN GÜNLÜĞE", 1630, (
            ("10 / 11 / 06 / 07 / 12", ["Arama, barkod, özel yiyecek", "Tarif veya porsiyon seçimi", "Önce kaynağı belirler"], BLUE),
            ("food_log_entries", ["date / meal / food_name / amount", "kcal / protein_g / carbs_g / fat_g", "source; source_ref koşullu, FK değil"], base.GREEN),
            ("05 / 04 / 08", ["Günlük: öğün satırlarını okur", "Ana: günlük toplamı hesaplar", "İlerleme: tarihleri kullanır"], COPPER),
        )),
        ("4  SU TAKİBİ", 2280, (
            ("04 Ana sayfa", ["Bardak ekle veya azalt", "Seçilen yerel gün", "Ayrı ekran mockupu yok"], BLUE),
            ("water_logs", ["date / glasses", "Yerel: date UNIQUE", "Bulut: UNIQUE(user_id, date)"], base.GREEN),
            ("04 Ana / 08 İlerleme", ["Günlük su miktarını okur", "İlerleme yüzdesini hesaplar", "Hedef 10 bardak: kod sabiti"], COPPER),
        )),
        ("5  ÖZEL YİYECEK BAĞLANTISI", 2930, (
            ("06 Özel yiyecek", ["Ad, porsiyon, besin değerleri", "Gerekirse barkod da kaydedilir", "custom_foods satırı oluşturur"], BLUE),
            ("custom_foods → food_log_entries", ["id → source_ref yalnız source='custom'", "Kimlik TEXT olarak kopyalanır", "Bu ilişki SQL FK değildir"], base.GREEN),
            ("05 Günlük / 04 Ana", ["Kayıt anındaki değerleri okur", "Özel yiyecek sonradan değişse de", "Eski günlük satırı değişmez"], COPPER),
        )),
    ]
    for title, y, nodes in rows:
        p.text(100, y, title, 37, base.GREEN, True)
        box_y = y+60
        for x, node in zip((100, 2770, 5440), nodes):
            label, lines, color = node
            trace_card(p, x, box_y, 2060, 420, label, lines, color)
        arrow(p, (2170, box_y+210), (2750, box_y+210), BLUE, 7)
        arrow(p, (4840, box_y+210), (5420, box_y+210), base.GREEN, 7)
    p.save(f"{STEM}_veri_izi")


def main() -> Path:
    base.verify_sources()
    cloud = cloud_columns()
    local = local_columns()
    assert len(SCREENS) == 12
    assert {name[:2] for name in (s["image"] for s in SCREENS)} == {
        f"{i:02d}" for i in range(1, 13)
    }
    sql = (ROOT / "supabase" / "migrations" /
           "20261007140000_initial_schema.sql").read_text(encoding="utf-8")
    assert sql.count("references auth.users (id) on delete cascade") == 5
    assert "unique (user_id, date)" in sql
    OUT.mkdir(parents=True, exist_ok=True)
    assert len(MATRIX_ROWS) == 12
    overview(cloud)
    mapping_matrix(1, 6, 1)
    mapping_matrix(7, 12, 2)
    full_cloud_poster(cloud)
    local_tables(local)
    traces()
    path = OUT / PDF_NAME
    pdf = pdf_canvas.Canvas(str(path), pagesize=(2280, 1494), pageCompression=1)
    pdf.setTitle("Denge - Ekrandan Tabloya Kullanici Akisi")
    pdf.drawImage(str(OUT / f"{STEM}.png"), 0, 0, 2280, 1494)
    pdf.showPage()
    for number in (1, 2):
        pdf.setPageSize((2280, 930))
        pdf.drawImage(str(OUT / f"{STEM}_matris_{number}.png"), 0, 0, 2280, 930)
        pdf.showPage()
    pdf.setPageSize((2080, 1088))
    pdf.drawImage(str(OUT / "denge_bulut_er_tam.png"), 0, 0, 2080, 1088)
    pdf.showPage()
    pdf.setPageSize((2080, 1004))
    pdf.drawImage(str(OUT / f"{STEM}_yerel_tablolar.png"), 0, 0, 2080, 1004)
    pdf.showPage()
    pdf.setPageSize((2280, 1089))
    pdf.drawImage(str(OUT / f"{STEM}_veri_izi.png"), 0, 0, 2280, 1089)
    pdf.showPage()
    pdf.save()
    return path


if __name__ == "__main__":
    print(main())
