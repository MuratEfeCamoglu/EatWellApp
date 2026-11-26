"""Put every Denge mockup beside full schema cards and relationship notes."""

from __future__ import annotations

from pathlib import Path

from PIL import Image
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from generate_full_er_diagrams import cloud_columns
from generate_screen_er_mapping import SCREENS


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "output" / "pdf" / "Denge_Mockup_Tablo_ve_Baglanti_Rehberi.pdf"
MOCKUPS = ROOT / "mockups"
W, H = 2600, 1650

FONT_DIR = Path("C:/Windows/Fonts")
pdfmetrics.registerFont(TTFont("Segoe", str(FONT_DIR / "segoeui.ttf")))
pdfmetrics.registerFont(TTFont("Segoe-Bold", str(FONT_DIR / "segoeuib.ttf")))

BG = HexColor("#F5F8F4")
WHITE = HexColor("#FFFFFF")
INK = HexColor("#17291F")
MUTED = HexColor("#53675A")
GREEN = HexColor("#187748")
GREEN_PALE = HexColor("#E5F4EB")
BLUE = HexColor("#246FA2")
BLUE_PALE = HexColor("#E8F3FB")
ORANGE = HexColor("#A95B24")
ORANGE_PALE = HexColor("#FFF1E4")
EDGE = HexColor("#CEDFD3")


# The fields highlighted on each card are read or written by the mockup.
# The entire physical cloud table is still printed on that card.
USAGE: dict[int, list[tuple[str, str, set[str], str]]] = {
    1: [],
    2: [
        ("auth.users", "YAZ / Supabase Auth", {"email", "encrypted_password"},
         "Kayıt kimliği auth.users.id -> profiles.user_id. Şifre özetini Auth yönetir."),
        ("profiles", "YAZ* / yerel profil", {"user_id", "name", "email", "allergies", "allergy_note", "consent_version", "consent_at"},
         "Sonraki hedef ekranı aynı profili genişletir; profiles.user_id -> auth.users.id gerçek PK/FK."),
    ],
    3: [
        ("profiles", "YAZ* / hedefler", {"weight_goal", "goal_weight_kg", "weekly_pace_kg", "calorie_goal", "protein_goal_g", "carbs_goal_g", "fat_goal_g", "weight_kg"},
         "Ana sayfa ve ilerleme bu hedefleri okur. profiles.user_id -> auth.users.id gerçek PK/FK."),
        ("weight_entries", "YAZ / ilk kilo", {"date", "kg", "measured_at"},
         "İlerleme grafiği bu ölçümleri okur. weight_entries.user_id -> auth.users.id gerçek FK."),
    ],
    4: [
        ("profiles", "OKU / hedef ve isim", {"name", "calorie_goal", "protein_goal_g", "carbs_goal_g", "fat_goal_g"},
         "Günlük hedefleri gösterilir. profiles.user_id -> auth.users.id gerçek PK/FK."),
        ("food_log_entries", "OKU / tüketim", {"date", "meal", "food_name", "kcal", "protein_g", "carbs_g", "fat_g"},
         "Öğün ve gün toplamı satırlardan hesaplanır. user_id -> auth.users.id gerçek FK."),
        ("water_logs", "OKU / YAZ / su", {"date", "glasses"},
         "Su kartı ve ilerleme bunu kullanır. user_id -> auth.users.id gerçek FK."),
    ],
    5: [
        ("profiles", "OKU / günlük hedef", {"calorie_goal"},
         "Günlük ekranının hedefidir. profiles.user_id -> auth.users.id gerçek PK/FK."),
        ("food_log_entries", "OKU / YAZ / öğünler", {"date", "meal", "food_name", "brand", "serving_label", "amount", "kcal", "protein_g", "carbs_g", "fat_g"},
         "Ana sayfa ve ilerleme bu satırları okur. user_id -> auth.users.id gerçek FK."),
    ],
    6: [
        ("custom_foods", "YAZ / özel yiyecek", {"name", "brand", "serving_label", "kcal_per_serving", "protein_g", "carbs_g", "fat_g", "category", "barcode"},
         "Arama ve barkod ekranı bunu okur. custom_foods.user_id -> auth.users.id gerçek FK."),
        ("food_log_entries", "YAZ / yalnız günlüğe eklenirse", {"food_name", "brand", "serving_label", "amount", "kcal", "protein_g", "carbs_g", "fat_g", "source", "source_ref"},
         "source_ref = custom_foods.id metnidir; SQL FK değildir. Günlük ve ana sayfa okur."),
    ],
    7: [
        ("food_log_entries", "YAZ / günlüğe eklenirse", {"food_name", "serving_label", "amount", "kcal", "protein_g", "carbs_g", "fat_g", "source", "source_ref"},
         "source='recipe'; tarif kod kataloğundan gelir, SQL tarif FK'si yoktur. user_id -> auth.users.id FK."),
    ],
    8: [
        ("profiles", "OKU / hedef", {"goal_weight_kg", "weight_kg"},
         "Kilo hedefine kalan miktar hesaplanır. profiles.user_id -> auth.users.id PK/FK."),
        ("weight_entries", "OKU / kilo grafiği", {"date", "kg", "measured_at"},
         "Grafik ölçümlerden çizilir. weight_entries.user_id -> auth.users.id FK."),
        ("water_logs", "OKU / su ilerlemesi", {"date", "glasses"},
         "Günlük su yüzdesi hesaplanır. water_logs.user_id -> auth.users.id FK."),
        ("food_log_entries", "OKU / seri", {"date"},
         "Seri kayıt tarihlerinden hesaplanır. food_log_entries.user_id -> auth.users.id FK."),
    ],
    9: [
        ("profiles", "OKU / kişisel bilgiler", {"name", "email", "weight_kg", "goal_weight_kg"},
         "Profil sayfası yerel profili okur; bulut kopyasında user_id -> auth.users.id PK/FK."),
        ("weight_entries", "OKU / ölçüm geçmişi", {"date", "kg", "measured_at"},
         "Kilo geçmişi buradan gelir. user_id -> auth.users.id gerçek FK."),
        ("water_logs", "OKU / istatistik", {"date", "glasses"},
         "İstatistik hesaplanır. user_id -> auth.users.id gerçek FK."),
        ("food_log_entries", "OKU / seri ve rozet", {"date", "kcal", "protein_g", "carbs_g", "fat_g"},
         "Seri ve rozetler hesaplanır; ayrı rozet tablosu yok. user_id -> auth.users.id FK."),
    ],
    10: [
        ("custom_foods", "OKU / kendi yiyeceklerim", {"name", "brand", "category", "kcal_per_serving", "protein_g", "carbs_g", "fat_g"},
         "Seçilen ürün porsiyon ekranına aktarılır. user_id -> auth.users.id gerçek FK."),
        ("food_log_entries", "YAZ / hızlı ekleme seçilirse", {"food_name", "serving_label", "amount", "kcal", "source", "source_ref"},
         "Özel üründe source_ref = custom_foods.id; TEXT eşleşme, SQL FK değil."),
    ],
    11: [
        ("custom_foods", "OKU / barkod araması", {"barcode", "name", "brand", "serving_label", "kcal_per_serving", "protein_g", "carbs_g", "fat_g"},
         "Eşleşme yoksa kod/harici katalog aranır. Tarama satır yazmaz; sonraki 12'de günlük oluşur."),
    ],
    12: [
        ("food_log_entries", "YAZ / öğüne ekle", {"date", "meal", "food_name", "brand", "serving_label", "amount", "kcal", "protein_g", "carbs_g", "fat_g", "source", "source_ref", "logged_at"},
         "source_ref burada barkod TEXT değeridir, FK değil. user_id -> auth.users.id gerçek FK."),
    ],
}


def tx(c: canvas.Canvas, x: float, top: float, value: str, size: float,
       color=INK, bold=False, max_width: float | None = None) -> None:
    font = "Segoe-Bold" if bold else "Segoe"
    if max_width:
        while pdfmetrics.stringWidth(value, font, size) > max_width and size > 10:
            size -= 0.25
    c.setFont(font, size)
    c.setFillColor(color)
    c.drawString(x, H-top, value)


def rect(c: canvas.Canvas, x: float, top: float, w: float, h: float,
         fill, stroke=None, radius=12) -> None:
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.setLineWidth(1.4)
    c.roundRect(x, H-top-h, w, h, radius, fill=1, stroke=bool(stroke))


def wrap(value: str, font: str, size: float, width: float) -> list[str]:
    rows: list[str] = []
    cur = ""
    for word in value.split():
        candidate = f"{cur} {word}" if cur else word
        if cur and pdfmetrics.stringWidth(candidate, font, size) > width:
            rows.append(cur)
            cur = word
        else:
            cur = candidate
    if cur:
        rows.append(cur)
    return rows


def text_lines(c: canvas.Canvas, x: float, top: float, value: str,
               width: float, size=16, gap=21, color=INK, bold=False,
               max_rows=3) -> None:
    font = "Segoe-Bold" if bold else "Segoe"
    rows = wrap(value, font, size, width)
    assert len(rows) <= max_rows, (value, rows)
    for i, row in enumerate(rows):
        tx(c, x, top+i*gap, row, size, color, bold)


def table_card(c: canvas.Canvas, x: float, top: float, title: str, action: str,
               columns: list[tuple[str, str, str]], highlighted: set[str],
               onward: str) -> None:
    w, h = 930, 650
    rect(c, x, top, w, h, WHITE, EDGE, 15)
    rect(c, x, top, w, 65, GREEN, radius=15)
    rect(c, x, top+40, w, 25, GREEN, radius=0)
    tx(c, x+24, top+43, title, 29, WHITE, True)
    tx(c, x+24, top+91, action, 17, GREEN, True)
    tx(c, x+w-325, top+91, "Renkli satır = ekranda kullanılan", 13, MUTED)
    row_start = top+123
    gap = 18.5
    for i, (name, kind, key) in enumerate(columns):
        y = row_start+i*gap
        if name in highlighted:
            rect(c, x+14, y-14, w-28, gap, GREEN_PALE, radius=2)
        elif i % 2 == 0:
            rect(c, x+14, y-14, w-28, gap, BG, radius=2)
        if key:
            tx(c, x+23, y, f"[{key}]", 11, GREEN, True)
        tx(c, x+100, y, name, 14.5, INK, name in highlighted)
        tx(c, x+653, y, kind, 13.5, MUTED)
    divider = top+541
    c.setStrokeColor(EDGE)
    c.line(x+18, H-divider, x+w-18, H-divider)
    relation = ("Supabase yönetimli: bu repo auth.users şemasını oluşturmaz."
                if title == "auth.users" else
                f"GERÇEK FK: {title}.user_id -> auth.users.id"
                if title != "public.profiles" else
                "GERÇEK FK: profiles.user_id (PK/FK) -> auth.users.id")
    tx(c, x+24, top+571, relation, 15, GREEN, True, max_width=w-48)
    text_lines(c, x+24, top+602, f"SONRA: {onward}", w-48, 15.2, 19,
               MUTED, max_rows=2)


def auth_card(c: canvas.Canvas, x: float, top: float, action: str,
              highlighted: set[str], onward: str) -> None:
    auth = [
        ("id", "UUID", "PK"),
        ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ]
    table_card(c, x, top, "auth.users", action, auth, highlighted, onward)
    rect(c, x+25, top+260, 880, 190, BLUE_PALE, radius=12)
    for i, row in enumerate([
        "Supabase Auth tarafından yönetilir.",
        "Repo yalnız uygulama tablolarının bu hesaba FK bağını tanımlar.",
        "Bu dört alan seçilmiş alanlardır; Auth'un tam iç şeması değildir.",
        "Parola düz metin olarak profiles tablosunda tutulmaz.",
    ]):
        tx(c, x+48, top+309+i*36, row, 17, BLUE if i == 0 else MUTED,
           i == 0, max_width=825)


def no_table_card(c: canvas.Canvas, x: float, top: float, index: int) -> None:
    rect(c, x, top, 1910, 650, WHITE, EDGE, 15)
    rect(c, x, top, 1910, 75, GREEN, radius=15)
    rect(c, x, top+45, 1910, 30, GREEN, radius=0)
    tx(c, x+28, top+48, "Bu ekranda SQL tablosu kullanılmıyor", 30, WHITE, True)
    tx(c, x+30, top+149, "01 Karşılama", 26, INK, True)
    text_lines(c, x+30, top+200,
               "Tanıtım ve kayıt yönlendirmesi gösterilir. Henüz hesap veya kullanıcı satırı oluşmaz.",
               1780, 20, 30)
    rect(c, x+30, top+300, 1830, 190, BLUE_PALE, radius=12)
    tx(c, x+60, top+356, "SONRA", 22, BLUE, True)
    text_lines(c, x+60, top+405,
               "02 Kayıt ve alerjen seçimi -> auth.users hesabı; ad, alerji ve rıza yerel profilinde."
               " Bulut izni verilirse profiles satırı oluşur.",
               1700, 21, 31)


def mapping_panel(c: canvas.Canvas, x: float, top: float,
                  screen: dict, index: int) -> None:
    rect(c, x, top, 1910, 625, WHITE, EDGE, 15)
    rect(c, x, top, 1910, 62, BLUE, radius=15)
    rect(c, x, top+39, 1910, 23, BLUE, radius=0)
    tx(c, x+25, top+41, "Mockuptaki öğe -> tabloda kullanılan alan", 25, WHITE, True)
    for i, (label, field) in enumerate(screen["rows"]):
        y = top+110+i*72
        rect(c, x+20, y-25, 1870, 62, BG if i % 2 else BLUE_PALE, radius=8)
        tx(c, x+36, y+3, label, 16.5, INK, True, max_width=570)
        text_lines(c, x+620, y+2, field, 1230, 16.2, 21, MUTED, max_rows=2)
    tx(c, x+25, top+581, "* profiles bulut kopyasıdır; cihaz profili SharedPreferences içinde tutulur.",
       16, GREEN, True, max_width=1850)
    if index == 2:
        tx(c, x+25, top+608,
           "Bu birleşik kayıt/alerjen mockupı tasarım önerisidir; uygulamada kayıt ve sağlık rızası ayrı ekranlardır.",
           15.2, MUTED, max_width=1850)


def context_panel(c: canvas.Canvas, x: float, top: float, screen: dict) -> None:
    rect(c, x, top, 930, 650, WHITE, EDGE, 15)
    rect(c, x, top, 930, 65, BLUE, radius=15)
    rect(c, x, top+40, 930, 25, BLUE, radius=0)
    tx(c, x+24, top+43, "Bağlantı ve sonraki kullanım", 27, WHITE, True)
    tx(c, x+28, top+125, "TABLOLAR ARASI GERÇEK BAĞ", 18, GREEN, True)
    text_lines(c, x+28, top+166, screen["relation"], 865,
               18, 27, INK, max_rows=5)
    rect(c, x+26, top+310, 878, 262, BLUE_PALE, radius=13)
    tx(c, x+49, top+360, "SONRA NE OLUR?", 18, BLUE, True)
    text_lines(c, x+49, top+403, screen["flow"], 825,
               17.2, 26, INK, max_rows=6)


def draw_page(c: canvas.Canvas, index: int, screen: dict,
              schema: dict[str, list[tuple[str, str, str]]]) -> None:
    rect(c, 0, 0, W, H, BG, radius=0)
    tx(c, 55, 72, f"{index:02d} | {screen['title']}", 34, INK, True)
    tx(c, 55, 111,
       "Solda mockup; sağda kullanılan tabloların bütün sütunları ve türleri. Yeşil satırlar bu ekrandaki alanlardır.",
       17.5, MUTED)
    rect(c, 55, 150, 515, 1410, WHITE, EDGE, 17)
    image_path = MOCKUPS / screen["image"]
    with Image.open(image_path) as im:
        iw, ih = im.size
    scale = min(485/iw, 1350/ih)
    dw, dh = iw*scale, ih*scale
    c.drawImage(ImageReader(str(image_path)), 55+(515-dw)/2,
                H-(176+dh), dw, dh, mask="auto")

    items = USAGE[index]
    x1, x2 = 620, 1600
    if not items:
        no_table_card(c, x1, 160, index)
        mapping_panel(c, x1, 835, screen, index)
    else:
        coords = [(x1, 160), (x2, 160), (x1, 835), (x2, 835)]
        for (name, action, highlighted, onward), (x, top) in zip(items, coords):
            if name == "auth.users":
                auth_card(c, x, top, action, highlighted, onward)
            else:
                table_card(c, x, top, f"public.{name}", action,
                           schema[name], highlighted, onward)
        if len(items) <= 2:
            mapping_panel(c, x1, 835, screen, index)
        if len(items) == 1:
            context_panel(c, x2, 160, screen)
        elif len(items) == 3:
            context_panel(c, x2, 835, screen)

    tx(c, 58, 1596,
       "Gerçek bağlar bulut PostgreSQL şemasındadır. Profil cihazda SharedPreferences; günlük/su/kilo/özel ürün önce Drift SQLite'a yazılır.",
       16, MUTED, max_width=2390)
    tx(c, 2470, 1596, f"{index} / 12", 16, GREEN, True)


def main() -> None:
    schema = cloud_columns()
    assert len(SCREENS) == 12 and len(USAGE) == 12
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    c = canvas.Canvas(str(OUTPUT), pagesize=(W, H), pageCompression=1)
    c.setTitle("Denge - Mockup Yanında Tam Tablo ve Bağlantı Rehberi")
    for i, screen in enumerate(SCREENS, 1):
        draw_page(c, i, screen, schema)
        c.showPage()
    c.save()
    print(OUTPUT)


if __name__ == "__main__":
    main()
