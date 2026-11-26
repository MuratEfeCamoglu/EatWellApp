"""Present all twelve mockups beside their actual schema field mappings."""

from __future__ import annotations

from pathlib import Path

from PIL import Image
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas


ROOT = Path(__file__).resolve().parents[1]
MOCKUPS = ROOT / "mockups"
OUTPUT = MOCKUPS / "Denge_12_Ekran_ER_Eslesmesi.pdf"
FONT_DIR = Path("C:/Windows/Fonts")
pdfmetrics.registerFont(TTFont("Segoe", str(FONT_DIR / "segoeui.ttf")))
pdfmetrics.registerFont(TTFont("SegoeBold", str(FONT_DIR / "segoeuib.ttf")))

W, H = 1440, 810
BG = HexColor("#F5F8F4")
WHITE = HexColor("#FFFFFF")
DARK = HexColor("#15241C")
GREEN = HexColor("#1C7849")
MUTED = HexColor("#52665A")
BORDER = HexColor("#D4E3D8")
PALE = HexColor("#E5F3E9")


# Each row names a visible screen element and the concrete cloud ER column(s).
# An asterisk on profiles means cloud consent is required; local profile fields
# live in SharedPreferences. Diagram notes distinguish logical flows from FKs.
SCREENS = [
    {
        "image": "01_karsilama.png", "title": "Karşılama",
        "rows": [("Tanıtım ve kayıt yönlendirmesi", "SQL tablosu veya kullanıcı satırı yok")],
        "relation": "Bu ekran bir veritabanı ilişkisi kurmaz.",
        "flow": "Kayıt ekranına geçiş yalnız uygulama gezinmesidir.",
    },
    {
        "image": "02_kayit_ve_alerjen_secimi.png", "title": "Kayıt ve alerjen seçimi",
        "rows": [
            ("Ad Soyad", "Yerel profil → profiles.name*"),
            ("E-posta", "auth.users.email; profiles.email* kopyası"),
            ("Şifre", "auth.users.encrypted_password (hash; Auth yönetir)"),
            ("Alerjen seçimi", "Yerel profil → profiles.allergies*"),
            ("Diğer alerji", "Yerel profil → profiles.allergy_note*"),
            ("Sağlık rızası", "Yerel rıza → profiles.consent_version / consent_at*"),
        ],
        "relation": "profiles.user_id (PK/FK) → auth.users.id (PK).",
        "flow": "Bu birleşik ekran tasarım önerisidir; gerçek uygulamada kayıt ve sağlık rızası ayrı ekranlardır. Şifre profil tablosuna yazılmaz.",
    },
    {
        "image": "03_hedef_belirleme.png", "title": "Hedef belirleme",
        "rows": [
            ("Hedef yönü", "profiles.weight_goal*"),
            ("Hedef kilo", "profiles.goal_weight_kg*"),
            ("Haftalık tempo", "profiles.weekly_pace_kg*"),
            ("Hesaplanan kalori hedefi", "profiles.calorie_goal*"),
            ("Hesaplanan makro hedefleri", "profiles.protein_goal_g / carbs_goal_g / fat_goal_g*"),
        ],
        "relation": "profiles.user_id (PK/FK) ve weight_entries.user_id (FK) → auth.users.id (PK).",
        "flow": "Hedefler önce yerel profilde tutulur. İlk kilo ölçümü ayrıca weight_entries satırı oluşturur; güncel değer profiles.weight_kg* alanına kopyalanabilir.",
    },
    {
        "image": "04_ana_sayfa.png", "title": "Ana sayfa",
        "rows": [
            ("İsim", "profiles.name*"),
            ("Kalori ve makro hedefleri", "profiles.calorie_goal / protein_goal_g / carbs_goal_g / fat_goal_g*"),
            ("Tüketim özeti", "food_log_entries.kcal / protein_g / carbs_g / fat_g toplamı"),
            ("Öğün kartları", "food_log_entries.date / meal / food_name"),
            ("Su kartı", "water_logs.date / glasses"),
            ("Seri", "food_log_entries.date değerlerinden hesaplanır"),
        ],
        "relation": "profiles, food_log_entries ve water_logs: her birinin user_id alanı auth.users.id'ye FK.",
        "flow": "Tüketim ve seri hesaplanan değerlerdir; ayrı özet/seri tablosu yoktur. Su hedefi (10 bardak) kod sabitidir.",
    },
    {
        "image": "05_beslenme_gunlugu.png", "title": "Beslenme günlüğü",
        "rows": [
            ("Seçilen gün", "food_log_entries.date"),
            ("Öğün", "food_log_entries.meal"),
            ("Yiyecek ve porsiyon", "food_log_entries.food_name / brand / serving_label / amount"),
            ("Kalori ve makrolar", "food_log_entries.kcal / protein_g / carbs_g / fat_g"),
            ("Günlük hedef", "profiles.calorie_goal*"),
        ],
        "relation": "food_log_entries.user_id → auth.users.id; profiles.user_id → auth.users.id.",
        "flow": "Öğün için ayrı tablo yoktur. Gün ve öğün toplamları yemek satırlarından hesaplanır.",
    },
    {
        "image": "06_kendi_yiyecegini_ekle.png", "title": "Kendi yiyeceğini ekle",
        "rows": [
            ("Yiyecek adı ve marka", "custom_foods.name / brand"),
            ("Porsiyon", "custom_foods.serving_label"),
            ("Kalori", "custom_foods.kcal_per_serving"),
            ("Makrolar", "custom_foods.protein_g / carbs_g / fat_g"),
            ("Kategori", "custom_foods.category"),
            ("Günlüğe ekleme", "food_log_entries: ad, porsiyon, besin değerleri, source_ref"),
        ],
        "relation": "custom_foods.user_id ve food_log_entries.user_id → auth.users.id.",
        "flow": "Eklemede değerler yemek günlüğüne kopyalanır; source_ref=custom_foods.id metindir, FK değildir. Sonraki özel yiyecek değişikliği eski günlüğü değiştirmez.",
    },
    {
        "image": "07_tarif_detayi_ve_gunluge_ekle.png", "title": "Tarif detayı ve günlüğe ekleme",
        "rows": [
            ("Tarif ve malzemeler", "Kod içindeki recipes.dart; SQL tarif tablosu yok"),
            ("Favori seçimi", "Yerel SharedPreferences; SQL favori tablosu yok"),
            ("Günlüğe ekleme", "food_log_entries.food_name / serving_label / kcal / makrolar"),
            ("Kayıt kaynağı", "food_log_entries.source = 'recipe'"),
        ],
        "relation": "Yalnız oluşturulan food_log_entries.user_id → auth.users.id.",
        "flow": "Tarif ile günlük arasında SQL FK yoktur. Günlük satırı tarifin besin değerlerini ekleme anında kopyalar.",
    },
    {
        "image": "08_ilerleme.png", "title": "İlerleme",
        "rows": [
            ("Kilo grafiği", "weight_entries.date / kg / measured_at"),
            ("Hedef kilo", "profiles.goal_weight_kg*"),
            ("Güncel kilo", "profiles.weight_kg*; ölçümlerin son değeri"),
            ("Su ilerlemesi", "water_logs.glasses; 10 bardak hedefi kod sabiti"),
            ("Seri", "food_log_entries.date değerlerinden hesaplanır"),
        ],
        "relation": "weight_entries, profiles, water_logs ve food_log_entries: ayrı user_id FK'leri → auth.users.id.",
        "flow": "Grafik ve yüzdeler ölçüm/kayıt verisinden hesaplanır; ayrı ilerleme tablosu yoktur.",
    },
    {
        "image": "09_profil.png", "title": "Profil",
        "rows": [
            ("Ad ve e-posta", "profiles.name / email*; hesap e-postası auth.users.email"),
            ("Kilo ve hedef", "profiles.weight_kg / goal_weight_kg*"),
            ("Ölçüm geçmişi", "weight_entries.kg / date / measured_at"),
            ("Seri ve rozetler", "food_log_entries / water_logs verilerinden hesaplanır"),
            ("Ayarlar", "Yerel SharedPreferences; SQL ayar tablosu yok"),
        ],
        "relation": "profiles, weight_entries, food_log_entries ve water_logs: ayrı user_id FK'leri → auth.users.id.",
        "flow": "Rozetler, seri ve istatistikler hesaplanan değerlerdir; rozet/ayar tablosu yoktur.",
    },
    {
        "image": "10_yiyecek_arama.png", "title": "Yiyecek arama",
        "rows": [
            ("Hazır katalog", "Uygulama içi MockData; SQL katalog tablosu yok"),
            ("Kendi yiyeceklerim", "custom_foods.name / brand / category / besin değerleri"),
            ("Arama ve filtre", "Ekran/bellek işlemi; SQL arama kaydı yok"),
            ("Hızlı ekleme", "food_log_entries: seçilen yiyecek ve besin değerleri"),
            ("Özel yiyecek kaynağı", "food_log_entries.source='custom'; source_ref=custom_foods.id"),
        ],
        "relation": "custom_foods.user_id ve food_log_entries.user_id → auth.users.id.",
        "flow": "source_ref bir TEXT alanıdır, SQL FK değildir. Hazır katalog koddan okunur.",
    },
    {
        "image": "11_barkod_ile_urun_bulma.png", "title": "Barkodla ürün bulma",
        "rows": [
            ("Okunan barkod", "Önce custom_foods.barcode ile aranır"),
            ("Özel ürün bulunmazsa", "Yerel örnek katalog / Open Food Facts; SQL ürün tablosu yok"),
            ("Ürün ve besin değerleri", "Sonuç bellekte gösterilir; taramada kayıt oluşmaz"),
            ("Bilinmeyen ürünü kaydet", "custom_foods.barcode / name / serving_label / makrolar"),
            ("Günlüğe ekleme", "Sonraki adımda food_log_entries satırı oluşur"),
        ],
        "relation": "custom_foods.user_id → auth.users.id; günlük eklenirse food_log_entries.user_id → auth.users.id.",
        "flow": "Barkod okutmak tek başına yemek kaydı değildir. Ayrı bir barkod/ürün SQL tablosu yoktur.",
    },
    {
        "image": "12_porsiyon_ve_ogune_ekleme.png", "title": "Porsiyon ve öğüne ekleme",
        "rows": [
            ("Tarih ve öğün", "food_log_entries.date / meal='lunch'"),
            ("Ürün ve porsiyon", "food_log_entries.food_name / serving_label / amount"),
            ("Kalori ve makrolar", "food_log_entries.kcal / protein_g / carbs_g / fat_g"),
            ("Kaynak", "food_log_entries.source='barcode'"),
            ("Barkod", "food_log_entries.source_ref='8690504041218' (TEXT)"),
        ],
        "relation": "food_log_entries.user_id (FK) → auth.users.id (PK).",
        "flow": "source_ref bu örnekte barkod metnidir, FK değildir. Ürün değerleri yemek satırına kopyalanır.",
    },
]


def text(c: canvas.Canvas, x: float, y: float, value: str, size: float,
         color=DARK, bold: bool = False) -> None:
    c.setFillColor(color)
    c.setFont("SegoeBold" if bold else "Segoe", size)
    c.drawString(x, y, value)


def lines(value: str, font: str, size: float, max_width: float) -> list[str]:
    out: list[str] = []
    current = ""
    for word in value.split():
        candidate = f"{current} {word}" if current else word
        if current and pdfmetrics.stringWidth(candidate, font, size) > max_width:
            out.append(current)
            current = word
        else:
            current = candidate
    if current:
        out.append(current)
    return out


def wrapped(c: canvas.Canvas, x: float, top: float, value: str, max_width: float,
            size: float = 15, leading: float = 19, color=DARK,
            bold: bool = False) -> float:
    font = "SegoeBold" if bold else "Segoe"
    for index, row in enumerate(lines(value, font, size, max_width)):
        text(c, x, top - index * leading, row, size, color, bold)
    return top - len(lines(value, font, size, max_width)) * leading


def screen_page(c: canvas.Canvas, index: int, screen: dict) -> None:
    c.setFillColor(BG)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    text(c, 52, 755, f"{index:02d}  {screen['title']}", 29, DARK, True)
    text(c, 52, 727, "MOCKUP  /  ER DIYAGRAMI ALAN ESLESMESI", 13, GREEN, True)

    c.setFillColor(WHITE)
    c.setStrokeColor(BORDER)
    c.roundRect(43, 51, 378, 656, 19, stroke=1, fill=1)
    image_path = MOCKUPS / screen["image"]
    with Image.open(image_path) as im:
        iw, ih = im.size
    scale = min(350 / iw, 634 / ih)
    dw, dh = iw * scale, ih * scale
    c.drawImage(ImageReader(str(image_path)), 43 + (378 - dw) / 2,
                51 + (656 - dh) / 2, dw, dh, mask="auto")

    rx, rw = 453, 939
    c.setFillColor(PALE)
    c.roundRect(rx, 663, rw, 44, 12, stroke=0, fill=1)
    text(c, rx + 19, 679, "Ekranda görünen alan / işlem", 16, GREEN, True)
    text(c, rx + 397, 679, "ER tablosu ve alanı / gerçek veri kaynağı", 16, GREEN, True)

    row_top = 652
    row_height = 56
    for row_index, (label, field) in enumerate(screen["rows"]):
        y = row_top - (row_index + 1) * row_height
        c.setFillColor(WHITE)
        c.setStrokeColor(BORDER)
        c.roundRect(rx, y, rw, row_height - 5, 9, stroke=1, fill=1)
        wrapped(c, rx + 18, y + 30, label, 355, 14.3, 17, DARK, True)
        wrapped(c, rx + 397, y + 30, field, 510, 14.3, 17, DARK)

    c.setFillColor(PALE)
    c.roundRect(rx, 96, rw, 153, 15, stroke=0, fill=1)
    text(c, rx + 20, 220, "GERÇEK SQL BAĞI", 15, GREEN, True)
    wrapped(c, rx + 20, 196, screen["relation"], rw - 40,
            15.5, 21, DARK, True)
    text(c, rx + 20, 146, "VERİ AKIŞI / SINIR", 15, GREEN, True)
    wrapped(c, rx + 20, 122, screen["flow"], rw - 40, 14.5, 18, MUTED)

    text(c, 453, 67,
         "* Bulut profiles kopyası rıza varsa oluşur; profil cihazda SharedPreferences'tadır.",
         12.4, MUTED)
    text(c, 453, 45,
         "Yerel Drift tablolarında user_id/FK yok. ER bağları bulut public tablolarına aittir.",
         12.4, MUTED)
    text(c, 1304, 26, f"{index:02d} / 12", 13, GREEN, True)
    c.showPage()


def main() -> None:
    assert len(SCREENS) == 12
    assert len(list(MOCKUPS.glob("[0-9][0-9]_*.png"))) == 12
    pdf = canvas.Canvas(str(OUTPUT), pagesize=(W, H), pageCompression=1)
    pdf.setTitle("Denge - 12 Ekran ve ER Diyagramı Alan Eşleştirmesi")
    pdf.setAuthor("Denge proje sunumu")
    for index, screen in enumerate(SCREENS, 1):
        assert (MOCKUPS / screen["image"]).exists()
        assert 1 <= len(screen["rows"]) <= 6
        screen_page(pdf, index, screen)
    pdf.save()
    print(OUTPUT)


if __name__ == "__main__":
    main()
