"""Lay out team mockups beside complete, schema-derived table cards.

The illustrated public tables are the optional PostgreSQL backup. The same
cards also show the on-device Drift types where a matching SQLite table exists.
"""

from __future__ import annotations

from dataclasses import dataclass
from io import BytesIO
from pathlib import Path

from PIL import Image
from pypdf import PdfReader
from reportlab.lib import colors
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from generate_full_er_diagrams import cloud_columns, local_columns


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "mockups" / "Denge_Ekip_Mockuplari_Kaynak.pdf"
OUTPUT = ROOT / "output" / "pdf" / "Denge_Mockup_Yaninda_Tam_Tablolar.pdf"

W, H = 3200, 1800
BG = colors.HexColor("#F5F8F5")
INK = colors.HexColor("#12271E")
MUTED = colors.HexColor("#5C7165")
GREEN = colors.HexColor("#18764B")
PALE = colors.HexColor("#E5F3EA")
PALE2 = colors.HexColor("#F0F7F2")
EDGE = colors.HexColor("#D4E1D7")
BLUE = colors.HexColor("#226E99")
ORANGE = colors.HexColor("#AD671F")
WHITE = colors.white

pdfmetrics.registerFont(TTFont("Arial", r"C:\Windows\Fonts\arial.ttf"))
pdfmetrics.registerFont(TTFont("Arial-Bold", r"C:\Windows\Fonts\arialbd.ttf"))


@dataclass(frozen=True)
class Phone:
    page: int
    box: tuple[int, int, int, int]
    title: str


PHONES: dict[int, Phone] = {
    1: Phone(2, (275, 240, 870, 1492), "Karşılama"),
    2: Phone(2, (963, 238, 1478, 1488), "Hesap oluştur"),
    3: Phone(2, (1561, 235, 2074, 1490), "Alerjiler ve onay"),
    4: Phone(3, (168, 236, 737, 1490), "Aktivite düzeyi"),
    5: Phone(3, (868, 237, 1490, 1490), "Hedef seçimi"),
    6: Phone(3, (1567, 237, 2168, 1490), "Kişisel plan"),
    7: Phone(4, (426, 227, 753, 1497), "Ana sayfa"),
    8: Phone(4, (833, 230, 1438, 1498), "Su takibi"),
    9: Phone(4, (1525, 228, 1908, 1498), "Günlük"),
    10: Phone(5, (388, 227, 701, 1499), "Yiyecek ara"),
    11: Phone(5, (790, 236, 1397, 1498), "Yiyecek detayı"),
    12: Phone(5, (1478, 228, 1947, 1499), "Kendi yiyeceğin"),
    13: Phone(6, (520, 239, 1115, 1494), "Barkod tara"),
    14: Phone(6, (1219, 239, 1820, 1494), "Ürün bulundu"),
    15: Phone(7, (500, 230, 1026, 1499), "İlerleme"),
    16: Phone(7, (1111, 227, 1454, 1500), "Tarifler"),
    17: Phone(7, (1508, 226, 1854, 1498), "Tarif detayı"),
    18: Phone(8, (361, 231, 816, 1500), "Profil"),
    19: Phone(8, (894, 230, 1330, 1500), "Hedefler ve makrolar"),
    20: Phone(8, (1399, 231, 1998, 1500), "Bildirimler"),
    21: Phone(9, (590, 239, 1178, 1500), "Ayarlar"),
    22: Phone(9, (1267, 235, 1763, 1498), "Bulut yedekleme"),
    23: Phone(10, (426, 226, 754, 1497), "Ana sayfa · koyu"),
    24: Phone(10, (832, 230, 1438, 1498), "Su takibi · koyu"),
    25: Phone(10, (1525, 229, 1908, 1498), "Günlük · koyu"),
}


@dataclass(frozen=True)
class Group:
    title: str
    screens: tuple[int, ...]
    tables: tuple[str, ...]
    fields: dict[str, dict[str, str]]
    source_boxes: tuple[tuple[str, str], ...] = ()
    relation: str = ""
    note: str = ""
    cloud_only: bool = False


def same(ids: str, fields: str) -> dict[str, str]:
    return {field: ids for field in fields.split()}


GROUPS = [
    Group("Kayıt ve alerjenler", (1, 2, 3), ("auth.users", "profiles"), {
        "auth.users": same("02", "id email encrypted_password"),
        "profiles": {**same("02", "name email"),
                     **same("03", "allergies allergy_note consent_version consent_at")},
    }, relation="profiles.user_id [PK/FK] → auth.users.id [PK]",
       note="Google ile devam et düğmesi henüz işlem yapmaz. Sağlık ve bulut izinleri ayrı adımlardır."),
    Group("Kurulum ve hedef", (4, 5, 6), ("profiles", "weight_entries"), {
        "profiles": {**same("04", "activity_level"),
                     **same("05", "weight_goal goal_weight_kg weekly_pace_kg"),
                     **same("06", "name weight_kg calorie_goal protein_goal_g carbs_goal_g fat_goal_g")},
        "weight_entries": same("06", "date kg measured_at"),
    }, relation="profiles.user_id, weight_entries.user_id → auth.users.id [FK]",
       note="Bu sunumda cinsiyet, yaş, boy ve ilk kilo adımlarının ekranları bulunmuyor."),
    Group("Ana sayfa", (7, 23), ("profiles", "food_log_entries", "water_logs"), {
        "profiles": same("07,23", "name calorie_goal protein_goal_g carbs_goal_g fat_goal_g"),
        "food_log_entries": same("07,23", "date meal food_name kcal protein_g carbs_g fat_g"),
        "water_logs": same("07,23", "date glasses"),
    }, relation="Üç bulut tablosunun user_id alanı → auth.users.id [FK]"),
    Group("Su takibi", (8, 24), ("water_logs",), {
        "water_logs": same("08,24", "date glasses"),
    }, relation="water_logs.user_id → auth.users.id [FK]; UNIQUE(user_id, date)"),
    Group("Beslenme günlüğü", (9, 25), ("food_log_entries", "profiles"), {
        "food_log_entries": same("09,25", "date meal food_name serving_label amount kcal protein_g carbs_g fat_g"),
        "profiles": same("09,25", "calorie_goal"),
    }, relation="food_log_entries.user_id, profiles.user_id → auth.users.id [FK]"),
    Group("Yiyecek bul ve öğüne ekle", (10, 11), ("custom_foods", "food_log_entries"), {
        "custom_foods": same("10,11", "name brand serving_label category"),
        "food_log_entries": same("10,11", "date meal food_name brand serving_label amount kcal protein_g carbs_g fat_g source source_ref logged_at"),
    }, source_boxes=(("Katalog", "Uygulama kodundaki yiyecek listesi; SQL tablosu yok."),),
       relation="Her iki tablonun user_id alanı → auth.users.id [FK]"),
    Group("Kendi yiyeceğini ekle", (12,), ("custom_foods",), {
        "custom_foods": same("12", "name brand serving_label kcal_per_serving protein_g carbs_g fat_g category barcode"),
    }, relation="custom_foods.user_id → auth.users.id [FK]",
       note="Günlüğe sonradan eklenirse food_log_entries.source_ref = custom_foods.id metni; SQL FK değildir."),
    Group("Barkod tarama", (13, 14), ("custom_foods",), {
        "custom_foods": same("13,14", "barcode name brand serving_label kcal_per_serving protein_g carbs_g fat_g"),
    }, source_boxes=(("Diğer kaynaklar", "Kod içi örnek katalog ve Open Food Facts; ayrı ürün tablosu yok."),),
       relation="Miktar ve öğün onaylanınca food_log_entries satırı oluşur; source_ref SQL FK değildir.",
       note="custom_foods yalnız kullanıcının kendi ürünüyle eşleşirse okunur. Ayran etiketi görselde 100 g, kodda 1 şişe (250 ml)."),
    Group("İlerleme", (15,), ("profiles", "weight_entries", "water_logs", "food_log_entries"), {
        "profiles": same("15", "weight_kg goal_weight_kg"),
        "weight_entries": same("15", "date kg measured_at"),
        "water_logs": same("15", "date glasses"),
        "food_log_entries": same("15", "date meal kcal"),
    }, relation="Dört bulut tablosunun user_id alanı → auth.users.id [FK]"),
    Group("Tarifler", (16, 17), ("food_log_entries",), {
        "food_log_entries": same("17", "date meal food_name serving_label amount kcal protein_g carbs_g fat_g source logged_at"),
    }, source_boxes=(("Tarif kataloğu", "Uygulama kodunda; SQL tablosu yok."),
                    ("Favoriler", "Cihazdaki SharedPreferences: favorite_recipes.")),
       relation="Tarif → günlük ekleme uygulama işlemidir; tarif FK'si yok."),
    Group("Profil ve hedefler", (18, 19), ("profiles", "weight_entries", "food_log_entries", "water_logs"), {
        "profiles": {**same("18", "name email weight_kg goal_weight_kg calorie_goal"),
                     **same("19", "weight_goal weekly_pace_kg protein_goal_g carbs_goal_g fat_goal_g")},
        "weight_entries": same("18", "date kg"),
        "food_log_entries": same("18", "date kcal"),
        "water_logs": same("18", "date glasses"),
    }, relation="Dört bulut tablosunun user_id alanı → auth.users.id [FK]",
       note="Üyelik tarihi cihazda tutulur; seri, kayıt günü ve rozetler mevcut kayıtlardan hesaplanır."),
    Group("Bildirimler ve ayarlar", (20, 21), (), {},
          source_boxes=(("SharedPreferences · cihaz", "notification_settings: JSON; theme_mode: TEXT; locale: TEXT; text_scale: TEXT; reduce_motion: BOOLEAN."),
                        ("Hesap", "Oturum Supabase Auth tarafından yönetilir; bu ekranda yeni SQL tablosu yok.")),
          relation="Bildirim, tema ve erişilebilirlik tercihleri bulut tablolarına yazılmaz."),
    Group("Bulut yedekleme", (22,),
          ("profiles", "food_log_entries", "water_logs", "weight_entries", "custom_foods", "sync_state"),
          {"sync_state": same("22", "entity pulled_until")},
          source_boxes=(("İzin kaydı", "SharedPreferences: cloud_consent_version, cloud_consent_at; bulut rızası isteğe bağlı."),),
          relation="Beş public tablonun user_id alanı → auth.users.id [FK]; yerel sync_state içinde FK yok.",
          cloud_only=True),
]


def text(c: canvas.Canvas, x: float, y: float, value: str, size: float,
         color: colors.Color = INK, bold: bool = False) -> None:
    c.setFont("Arial-Bold" if bold else "Arial", size)
    c.setFillColor(color)
    c.drawString(x, y, value)


def rounded(c: canvas.Canvas, x: float, y: float, w: float, h: float,
            fill: colors.Color, *, stroke: colors.Color | None = None,
            radius: float = 22) -> None:
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.roundRect(x, y, w, h, radius, fill=1, stroke=int(stroke is not None))


def fit_text(c: canvas.Canvas, value: str, x: float, y: float, max_width: float,
             size: float, color: colors.Color, bold: bool = False,
             min_size: float = 13) -> None:
    font = "Arial-Bold" if bold else "Arial"
    while size > min_size and pdfmetrics.stringWidth(value, font, size) > max_width:
        size -= 0.5
    text(c, x, y, value, size, color, bold)


def phone_image(source_pages: list[Image.Image], number: int) -> Image.Image:
    p = PHONES[number]
    return source_pages[p.page - 1].crop(p.box)


def phones(c: canvas.Canvas, source_pages: list[Image.Image], group: Group) -> None:
    numbers = group.screens
    n = len(numbers)
    area_x, area_w = 60, 1380
    slot_w = area_w / n
    max_w = {1: 810, 2: 590, 3: 415}[n]
    max_h = 1350 if n < 3 else 1120
    for i, num in enumerate(numbers):
        image = phone_image(source_pages, num)
        iw, ih = image.size
        scale = min(max_w / iw, max_h / ih)
        dw, dh = iw * scale, ih * scale
        cx = area_x + (i + 0.5) * slot_w
        x, y = cx - dw / 2, 260 + (max_h - dh) / 2
        c.drawImage(ImageReader(image), x, y, width=dw, height=dh)
        rounded(c, cx - min(slot_w - 15, 410) / 2, 153,
                min(slot_w - 15, 410), 72, WHITE, stroke=EDGE, radius=18)
        text(c, cx - min(slot_w - 15, 410) / 2 + 18, 179,
             f"{num:02d}", 25, GREEN, True)
        fit_text(c, PHONES[num].title,
                 cx - min(slot_w - 15, 410) / 2 + 70, 179,
                 min(slot_w - 15, 410) - 80, 24, INK, True, min_size=17)


def union_columns(name: str, cloud: dict, local: dict) -> list[tuple[str, str, str, str]]:
    if name == "auth.users":
        return [
            ("id", "-", "UUID", "PK"),
            ("email", "-", "VARCHAR(255)?", ""),
            ("encrypted_password", "-", "VARCHAR(255)?", "HASH"),
            ("created_at", "-", "TIMESTAMPTZ?", ""),
        ]
    if name == "sync_state":
        return [(f, t, "-", k) for f, t, k in local[name]]
    cloud_rows = cloud[name]
    local_by_name = {f: (t, k) for f, t, k in local.get(name, [])}
    rows = [(f, local_by_name.get(f, ("-", ""))[0], t, k) for f, t, k in cloud_rows]
    cloud_names = {f for f, _, _ in cloud_rows}
    for f, t, k in local.get(name, []):
        if f not in cloud_names:
            rows.append((f, t, "-", k))
    return rows


def table_card(c: canvas.Canvas, name: str, x: float, y: float,
               w: float, h: float, cloud: dict, local: dict,
               highlighted: dict[str, str], *, cloud_only: bool = False) -> None:
    rows = union_columns(name, cloud, local)
    rounded(c, x, y, w, h, WHITE, stroke=EDGE, radius=24)
    rounded(c, x, y + h - 74, w, 74, GREEN, radius=20)
    fit_text(c, "public." + name if name not in ("auth.users", "sync_state") else name,
             x + 19, y + h - 49, w - 35, 27, WHITE, True, min_size=19)
    if name == "auth.users":
        subtitle = "Supabase Auth yönetimli · ilgili alanlar"
    elif name == "sync_state":
        subtitle = "Cihazdaki Drift / SQLite"
    elif name == "profiles":
        subtitle = "Bulut kopyası · profil cihazda SharedPreferences"
    elif cloud_only:
        subtitle = "Bulut kopyası · cihazdaki Drift eşleniği"
    else:
        subtitle = "Cihazdaki Drift / SQLite + isteğe bağlı bulut kopyası"
    fit_text(c, subtitle, x + 18, y + h - 105, w - 36,
             18, MUTED, min_size=14)
    table_top = y + h - 136
    table_bottom = y + 26
    header_h = 38
    row_h = min(46, (table_top - table_bottom - header_h) / max(len(rows), 1))
    if row_h < 21:
        raise ValueError(f"Table {name} too dense: {row_h:.1f}")
    x1 = x + 18
    compact_cloud = cloud_only and w <= 680
    use_dual = w > 680
    if compact_cloud:
        widths = [0.51, 0.34, 0.15]
        headers = ["ALAN", "SQLite" if name == "sync_state" else "PostgreSQL", "ROL"]
    elif use_dual:
        widths = [0.34, 0.19, 0.28, 0.09, 0.10]
        headers = ["ALAN", "SQLite", "PostgreSQL", "ROL", "EKRAN"]
    else:
        widths = [0.40, 0.19, 0.26, 0.15]
        headers = ["ALAN", "YEREL", "BULUT", "ROL"]
    table_w = w - 36
    starts = [x1]
    for f in widths[:-1]:
        starts.append(starts[-1] + table_w * f)
    c.setFillColor(PALE2)
    c.rect(x1, table_top - header_h, table_w, header_h, fill=1, stroke=0)
    for i, header in enumerate(headers):
        text(c, starts[i] + 6, table_top - 27, header,
             17 if w > 680 else 14, GREEN, True)
    font = 21 if w > 1200 else 17 if w > 680 else 18 if compact_cloud else 14.5
    for i, (field, local_type, cloud_type, role) in enumerate(rows):
        ry = table_top - header_h - (i + 1) * row_h
        used = highlighted.get(field, "")
        if used:
            c.setFillColor(PALE)
        else:
            c.setFillColor(WHITE if i % 2 else BG)
        c.rect(x1, ry, table_w, row_h, fill=1, stroke=0)
        base_y = ry + (row_h - font) / 2 + 4
        fit_text(c, field, starts[0] + 6, base_y,
                 table_w * widths[0] - 12, font, INK, bool(used), min_size=11)
        if compact_cloud:
            displayed_type = local_type if name == "sync_state" else cloud_type
            fit_text(c, displayed_type, starts[1] + 6, base_y,
                     table_w * widths[1] - 10, font - 1, MUTED, min_size=11)
            fit_text(c, role or used, starts[2] + 5, base_y,
                     table_w * widths[2] - 9, font - 1, GREEN, True, min_size=10)
        else:
            fit_text(c, local_type, starts[1] + 6, base_y,
                     table_w * widths[1] - 10, font - 1, MUTED, min_size=11)
            fit_text(c, cloud_type, starts[2] + 6, base_y,
                     table_w * widths[2] - 10, font - 1, MUTED, min_size=11)
        if not compact_cloud and use_dual:
            fit_text(c, role, starts[3] + 5, base_y,
                     table_w * widths[3] - 9, font - 1, GREEN, True, min_size=10)
            fit_text(c, used, starts[4] + 5, base_y,
                     table_w * widths[4] - 8, font - 1, GREEN, True, min_size=10)
        elif not compact_cloud:
            fit_text(c, (role + " " + used).strip(), starts[3] + 4, base_y,
                     table_w * widths[3] - 8, font - 2, GREEN, True, min_size=10)


def preference_card(c: canvas.Canvas, x: float, y: float, w: float, h: float) -> None:
    rounded(c, x, y, w, h, WHITE, stroke=EDGE, radius=24)
    rounded(c, x, y + h - 78, w, 78, GREEN, radius=20)
    text(c, x + 28, y + h - 51, "Cihaz tercihleri · SharedPreferences", 31, WHITE, True)
    text(c, x + 28, y + h - 119, "SQL tablosu değildir; buluta yedeklenmez.", 21, MUTED)
    rows = [
        ("notification_settings.mealReminders", "BOOLEAN", "20"),
        ("notification_settings.waterReminders", "BOOLEAN", "20"),
        ("notification_settings.weeklySummary", "BOOLEAN", "20"),
        ("notification_settings.breakfastMinutes", "INTEGER", "20"),
        ("notification_settings.lunchMinutes", "INTEGER", "20"),
        ("notification_settings.dinnerMinutes", "INTEGER", "20"),
        ("notification_settings.waterIntervalHours", "INTEGER", "20"),
        ("theme_mode", "TEXT", "21"),
        ("locale", "TEXT", "21"),
        ("text_scale", "TEXT", "21"),
        ("reduce_motion", "BOOLEAN", "21"),
    ]
    top = y + h - 168
    c.setFillColor(PALE2)
    c.rect(x + 25, top - 45, w - 50, 45, fill=1, stroke=0)
    for pos, label in [(x + 42, "ANAHTAR"), (x + 1020, "TÜR"), (x + 1370, "EKRAN")]:
        text(c, pos, top - 31, label, 21, GREEN, True)
    for i, (key, kind, screen) in enumerate(rows):
        ry = top - 45 - (i + 1) * 83
        c.setFillColor(PALE if i % 2 == 0 else WHITE)
        c.rect(x + 25, ry, w - 50, 83, fill=1, stroke=0)
        text(c, x + 42, ry + 27, key, 28, INK, True)
        text(c, x + 1020, ry + 27, kind, 26, MUTED)
        text(c, x + 1370, ry + 27, screen, 26, GREEN, True)
    text(c, x + 42, y + 60,
         "Hesap oturumu Supabase Auth tarafından yönetilir.", 22, MUTED)


def panel_layout(names: tuple[str, ...], x: float, y: float,
                 w: float, h: float) -> dict[str, tuple[float, float, float, float]]:
    gap = 25
    n = len(names)
    if n == 0:
        return {}
    if n == 1:
        return {names[0]: (x, y, w, h)}
    if n == 2:
        if names == ("auth.users", "profiles"):
            return {
                "auth.users": (x, y + h - 373, w, 373),
                "profiles": (x, y, w, h - 398),
            }
        cw = (w - gap) / 2
        return {names[0]: (x, y, cw, h), names[1]: (x + cw + gap, y, cw, h)}
    if n == 3:
        cw = (w - gap) / 2
        return {
            names[0]: (x, y, cw, h),
            names[1]: (x + cw + gap, y + (h + gap) / 2, cw, (h - gap) / 2),
            names[2]: (x + cw + gap, y, cw, (h - gap) / 2),
        }
    if n == 4:
        cw, ch = (w - gap) / 2, (h - gap) / 2
        return {name: (x + (i % 2) * (cw + gap),
                       y + (1 - i // 2) * (ch + gap), cw, ch)
                for i, name in enumerate(names)}
    if n == 6:
        cw, ch = (w - 2 * gap) / 3, (h - gap) / 2
        return {name: (x + (i % 3) * (cw + gap),
                       y + (1 - i // 3) * (ch + gap), cw, ch)
                for i, name in enumerate(names)}
    raise ValueError(f"Unsupported table count: {n}")


def draw_page(c: canvas.Canvas, source_pages: list[Image.Image],
              group: Group, index: int, cloud: dict, local: dict) -> None:
    c.setFillColor(BG)
    c.rect(0, 0, W, H, fill=1, stroke=0)
    c.setFillColor(GREEN)
    c.rect(0, H - 12, W, 12, fill=1, stroke=0)
    text(c, 65, H - 88, "DENGE", 40, GREEN, True)
    text(c, 255, H - 88, group.title, 41, INK, True)
    text(c, W - 170, H - 85, f"{index:02d} / {len(GROUPS):02d}", 24, MUTED, True)
    text(c, 1550, H - 90, "TAM TABLOLAR", 23, GREEN, True)
    text(c, 1550, H - 126,
         "Beş public tablonun tüm alanları izinle eşitlenir." if group.cloud_only
         else "Yeşil satır: yanında numarası yazan ekranda kullanılan alan.",
         19, MUTED)

    phones(c, source_pages, group)
    x, y, w, h = 1535, 228, 1605, 1370
    if group.tables:
        layout = panel_layout(group.tables, x, y, w, h)
        if len(group.tables) == 1:
            name = group.tables[0]
            desired = min(h, max(580, 185 + 50 * len(union_columns(name, cloud, local))))
            layout[name] = (x, y + (h - desired) / 2, w, desired)
        for name, rect in layout.items():
            table_card(c, name, *rect, cloud, local,
                       group.fields.get(name, {}), cloud_only=group.cloud_only)
    else:
        preference_card(c, x, y, w, h)

    if group.source_boxes and group.tables:
        source_y = 168 if group.tables else 930
        box_w = 1605 / len(group.source_boxes)
        for i, (name, detail) in enumerate(group.source_boxes):
            bx = x + i * box_w
            if group.tables:
                rounded(c, bx, source_y - 12, box_w - 12, 69, PALE2, radius=12)
                fit_text(c, name + ": " + detail, bx + 14, source_y + 15,
                         box_w - 35, 19, MUTED, min_size=14)
            else:
                fit_text(c, name, bx + 55, source_y, box_w - 80,
                         30, GREEN, True)
                # This text may be long; split into two lines without hiding it.
                words = detail.split()
                lines: list[str] = []
                line = ""
                for word in words:
                    test = (line + " " + word).strip()
                    if pdfmetrics.stringWidth(test, "Arial", 24) > box_w - 115 and line:
                        lines.append(line)
                        line = word
                    else:
                        line = test
                if line:
                    lines.append(line)
                for j, line in enumerate(lines):
                    text(c, bx + 55, source_y - 48 - j * 34, line, 24, INK)

    if group.relation:
        rounded(c, 60, 40, 3078, 89, WHITE, stroke=EDGE, radius=16)
        fit_text(c, group.relation, 86, 93, 2450, 23, GREEN, True, min_size=18)
        if group.note:
            fit_text(c, group.note, 86, 63, 2990, 19, ORANGE, min_size=15)
    c.showPage()


def main() -> None:
    source = PdfReader(SOURCE)
    if len(source.pages) != 10:
        raise ValueError("Expected 10 source mockup pages")
    source_pages = [Image.open(BytesIO(p.images[0].data)).convert("RGB")
                    for p in source.pages]
    if any(im.size != (2339, 1654) for im in source_pages):
        raise ValueError("Source image size changed; review phone crop boxes")
    seen = [num for group in GROUPS for num in group.screens]
    if sorted(seen) != list(range(1, 26)):
        raise ValueError("Every source screen 01-25 must occur exactly once")
    cloud, local = cloud_columns(), local_columns()
    for group in GROUPS:
        for table, fields in group.fields.items():
            valid = {r[0] for r in union_columns(table, cloud, local)}
            if not set(fields).issubset(valid):
                raise ValueError((table, set(fields) - valid))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    c = canvas.Canvas(str(OUTPUT), pagesize=(W, H), pageCompression=1)
    c.setTitle("Denge - Mockuplar ve tam tablo alanları")
    c.setAuthor("Denge proje ekibi")
    for index, group in enumerate(GROUPS, 1):
        draw_page(c, source_pages, group, index, cloud, local)
    c.save()
    print(OUTPUT)
    print(f"pages={len(PdfReader(OUTPUT).pages)} screens={len(seen)}")


if __name__ == "__main__":
    main()
