"""Add verified storage and relationship notes beside the team's mockup slides.

Usage:
  python tool/generate_team_mockup_data_deck.py

The source PDF is a user-supplied visual artifact. This script never treats its
labels as schema authority: table and field names come from the repository's
Drift tables and Supabase migrations. The final ER page is appended unchanged.
"""

from __future__ import annotations

from dataclasses import dataclass
from io import BytesIO
from pathlib import Path

from pypdf import PdfReader, PdfWriter
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "mockups" / "Denge_Ekip_Mockuplari_Kaynak.pdf"
ER = ROOT / "output" / "pdf" / "Denge_Kayit_Giris_Sonrasi_Zikzak_ER.pdf"
OUTPUT = ROOT / "output" / "pdf" / "Denge_25_Ekran_Mockup_Veri_Haritasi.pdf"

W, H = 1920, 1080
BG = colors.HexColor("#F4F8F5")
INK = colors.HexColor("#11261D")
MUTED = colors.HexColor("#587065")
GREEN = colors.HexColor("#17784A")
PALE = colors.HexColor("#E4F3EA")
BLUE = colors.HexColor("#2576A7")
AMBER = colors.HexColor("#B36A20")
AMBER_PALE = colors.HexColor("#FFF2DB")
EDGE = colors.HexColor("#D8E5DA")

pdfmetrics.registerFont(TTFont("Arial", r"C:\Windows\Fonts\arial.ttf"))
pdfmetrics.registerFont(TTFont("Arial-Bold", r"C:\Windows\Fonts\arialbd.ttf"))
pdfmetrics.registerFontFamily("Arial", normal="Arial", bold="Arial-Bold")


@dataclass(frozen=True)
class Screen:
    number: int
    title: str
    action: str
    fields: str
    relation: str
    note: str = ""


SCREENS: dict[int, list[Screen]] = {
    2: [
        Screen(1, "Karşılama", "Tanıtım; kayıt, giriş veya hesapsız kullanıma yönlendirir.",
               "Tablo okuma/yazma yok.", "Sonraki adım: auth.users veya yerel kurulum."),
        Screen(2, "Hesap oluştur", "E-posta/parola ile yeni hesap açar; ad soyadı alır.",
               "auth.users: id, email, parola özeti (Auth yönetir). Yerel profil: name, email; izinle public.profiles: name, email.",
               "Gerçek FK: profiles.user_id → auth.users.id.",
               "Google düğmesi kodda henüz işlevsiz."),
        Screen(3, "Alerjiler ve KVKK onayı", "Alerjenleri ve sağlık verisi rızasını kaydeder.",
               "Yerel profil: allergies, allergy_note, consent_version, consent_at; bulut izni varsa aynı alanlar public.profiles içinde.",
               "profiles.user_id → auth.users.id; bulut kopyası ayrıca izin ister.",
               "Sağlık rızası ve bulut yedekleme izni uygulamada ayrı adımlar."),
    ],
    3: [
        Screen(4, "Aktivite düzeyi", "Hesaplama için günlük hareket düzeyini seçer.",
               "Yerel profil; izinle public.profiles.activity_level TEXT.",
               "Kurulum verisi profile bağlanır; yeni SQL tablosu yok."),
        Screen(5, "Hedef seçimi", "Hedef yönü, hedef kilo ve haftalık tempoyu belirler.",
               "public.profiles: weight_goal TEXT, goal_weight_kg DOUBLE PRECISION, weekly_pace_kg DOUBLE PRECISION (yerel karşılıkları da var).",
               "Bu alanlar kalori/makro hedefi hesabına girer."),
        Screen(6, "Kişisel plan", "Hesaplanan enerji ve makro hedeflerini gösterir.",
               "public.profiles: calorie_goal INTEGER, protein_goal_g / carbs_goal_g / fat_goal_g INTEGER; ilk ölçüm: weight_entries.kg.",
               "Güncel kilo profiles.weight_kg içinde de tutulur.",
               "PDF'de önceki cinsiyet, yaş, boy ve kilo kurulum ekranları gösterilmiyor."),
    ],
    4: [
        Screen(7, "Ana sayfa", "Günlük kalori, makro, su ve öğün özetini okur.",
               "profiles.name ve hedefler; food_log_entries.date, meal, kcal, protein_g, carbs_g, fat_g; water_logs.glasses.",
               "Toplamlar ve seri satırlardan hesaplanır; özet tablosu yok."),
        Screen(8, "Ana sayfa · su takibi", "Bardak ekler veya günün su kaydını gösterir.",
               "water_logs: date TEXT, glasses INTEGER. Hedef: uygulama sabiti 10 bardak.",
               "Bulutta UNIQUE(user_id, date); user_id → auth.users.id."),
        Screen(9, "Günlük", "Seçili günün kayıtlarını öğüne göre listeler.",
               "food_log_entries: date, meal, food_name, serving_label, amount, kcal ve makrolar; profiles.calorie_goal.",
               "Her yiyecek ayrı satırdır; öğün ve toplam için ayrı tablo yok."),
    ],
    5: [
        Screen(10, "Yiyecek ara", "Kod içi katalog ve kullanıcının yiyeceklerini arar.",
               "Katalog: uygulama kodu. Kişisel ürün: custom_foods.name, brand, category, serving_label.",
               "Hızlı ekle → food_log_entries; arama sözü SQL tablosu değil."),
        Screen(11, "Yiyecek detayı ve öğün", "Porsiyon/öğün seçip günlüğe kayıt ekler.",
               "food_log_entries: date, meal, food_name, brand, serving_label, amount, kcal, protein_g, carbs_g, fat_g, source, logged_at.",
               "Besin değerleri kayıt anında kopyalanır; katalog FK'si yok."),
        Screen(12, "Yiyeceği kendin ekle", "Kişisel yiyecek oluşturur; sonra günlüğe eklenebilir.",
               "custom_foods: name, brand, serving_label, kcal_per_serving, protein_g, carbs_g, fat_g, category, barcode?.",
               "Günlüğe eklenirse source='custom', source_ref=id metni; SQL FK değil."),
    ],
    6: [
        Screen(13, "Barkod tara", "Kamera barkodu okur; tarama tek başına kayıt değildir.",
               "Önce custom_foods.barcode; sonra kod içi katalog ve Open Food Facts aranır.",
               "Sonraki ekran ürün sonucu; food_log_entries henüz yazılmaz."),
        Screen(14, "Ürün bulundu", "Ürünü ve besin değerlerini gösterip miktar seçtirir.",
               "custom_foods veya kod/API ürün bilgisi; ardından food_log_entries.source='barcode', source_ref=barkod metni.",
               "source_ref → barkod mantıksal bağı; SQL FK değil.",
               "Örnek Ayran 38 kcal / 1 şişe (250 ml); görseldeki '100 g' etiketi düzeltilmeli."),
    ],
    7: [
        Screen(15, "İlerleme", "Kilo grafiği, hedef yüzdesi, su ve seriyi okur.",
               "weight_entries.date, kg, measured_at; profiles.goal_weight_kg ve weight_kg; water_logs.glasses; food_log_entries.date.",
               "Grafik/yüzde/seri hesaplanır; ayrı ilerleme tablosu yok."),
        Screen(16, "Tarifler", "Tarif listesini ve favorileri gösterir.",
               "Tarif kataloğu kodda; favori başlıkları yerel SharedPreferences'ta.",
               "Tarif veya favori için SQL tablosu/FK yok."),
        Screen(17, "Tarif detayı", "Tarifi okur; favori değiştirir veya günlüğe ekler.",
               "Tarif içeriği kodda; favori yerel tercih; ekleme: food_log_entries ve source='recipe'.",
               "Tarif → günlük uygulama işlemidir; SQL FK yok."),
    ],
    8: [
        Screen(18, "Profil", "Kimlik, kilo hedefi ve hesaplanan başarıları gösterir.",
               "profiles.name, email, weight_kg, goal_weight_kg, calorie_goal; weight_entries.kg; günlük/su satırları.",
               "Seri ve rozet durumu hesaplanır; rozet tablosu yok."),
        Screen(19, "Hedefler ve makrolar", "Hedefi ve günlük enerji/makro değerlerini düzenler.",
               "profiles: weight_goal, goal_weight_kg, weekly_pace_kg, calorie_goal, protein_goal_g, carbs_goal_g, fat_goal_g.",
               "Önce yerel profil, izin varsa aynı profiles satırı buluta eşitlenir."),
        Screen(20, "Bildirimler", "Öğün/su/haftalık hatırlatmaları planlar.",
               "SharedPreferences: notification_settings JSON (seçimler, saatler, waterIntervalHours).",
               "Telefonun bildirim sistemi kullanılır; SQL bildirim tablosu yok."),
    ],
    9: [
        Screen(21, "Ayarlar", "Görünüm, dil, hesap ve veri eylemlerini açar.",
               "SharedPreferences: theme_mode, locale, text_scale, reduce_motion; hesap auth.users üzerinden.",
               "Tema/bildirim/birim tercihi için SQL tablo ilişkisi yok.",
               "Birimler, şifre değiştir ve gizlilik satırları bu ekranda henüz yer tutucu."),
        Screen(22, "Bulut yedekleme rızası", "İsteğe bağlı bulut iznini verir veya geri çeker.",
               "SharedPreferences: cloud_consent_version, cloud_consent_at; yerel sync_state: entity, pulled_until.",
               "İzin verilirse profiles + 4 kullanıcı veri tablosu auth.users.id hesabına eşitlenir; ayrı rıza SQL tablosu yok."),
    ],
    10: [
        Screen(23, "Ana sayfa · koyu", "7 numaralı ekranın koyu tema görünümü.",
               "Aynı okuma: profiles, food_log_entries, water_logs; theme_mode yerel tercih.",
               "Tema yeni tablo veya yeni FK üretmez."),
        Screen(24, "Su takibi · koyu", "8 numaralı ekranın koyu tema görünümü.",
               "Aynı okuma/yazma: water_logs.date, glasses; theme_mode yerel tercih.",
               "Bulut bağlantısı yine water_logs.user_id → auth.users.id."),
        Screen(25, "Günlük · koyu", "9 numaralı ekranın koyu tema görünümü.",
               "Aynı okuma: food_log_entries.date, meal, food_name, amount, kcal ve makrolar.",
               "Bulut bağlantısı yine food_log_entries.user_id → auth.users.id."),
    ],
}

GROUPS = {
    2: "Başlangıç ve hesap",
    3: "Kurulum ve hedef",
    4: "Günlük kullanım",
    5: "Yiyecek kaydı",
    6: "Barkod yolu",
    7: "İlerleme ve tarif",
    8: "Profil ve tercihler",
    9: "Ayarlar ve bulut",
    10: "Koyu tema",
}


def para(c: canvas.Canvas, text: str, x: float, top: float, width: float,
         *, size: int = 18, leading: int | None = None,
         color: colors.Color = INK, bold: bool = False) -> float:
    style = ParagraphStyle(
        "p", fontName="Arial-Bold" if bold else "Arial", fontSize=size,
        leading=leading or int(size * 1.32), textColor=color, spaceAfter=0,
    )
    p = Paragraph(text, style)
    _, h = p.wrap(width, 1000)
    p.drawOn(c, x, top - h)
    return top - h


def rounded(c: canvas.Canvas, x: float, y: float, w: float, h: float,
            fill: colors.Color, stroke: colors.Color | None = None,
            radius: int = 20) -> None:
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.roundRect(x, y, w, h, radius, fill=1, stroke=int(stroke is not None))


def slide_base(c: canvas.Canvas, page: int, image_bytes: bytes, title: str) -> None:
    c.setFillColor(BG)
    c.rect(0, 0, W, H, fill=1, stroke=0)
    rounded(c, 0, H - 11, W, 11, GREEN, radius=0)
    para(c, "DENGE  /  EKRAN - VERİ HARİTASI", 48, H - 37, 750,
         size=22, color=GREEN, bold=True)
    para(c, title, 48, H - 75, 1000, size=36, bold=True)
    para(c, f"{page:02d} / 11", W - 145, H - 45, 100, size=17,
         color=MUTED, bold=True)

    image_x, image_y, image_w = 48, 178, 1000
    image_h = image_w * 1654 / 2339
    rounded(c, image_x - 5, image_y - 5, image_w + 10, image_h + 10,
            colors.white, EDGE, 20)
    c.drawImage(ImageReader(BytesIO(image_bytes)), image_x, image_y,
                width=image_w, height=image_h)
    para(c, "GÖRSEL: ekip arkadaşının mockup PDF'si", 50, 139, 940,
         size=16, color=MUTED)
    para(c, "VERİ KAYNAĞI: Drift tabloları + Supabase migration + uygulama kodu",
         48, 67, 1500, size=16, color=MUTED)


def screen_card(c: canvas.Canvas, s: Screen, x: float, y: float,
                w: float, h: float) -> None:
    rounded(c, x, y, w, h, colors.white, EDGE, 20)
    rounded(c, x + 17, y + h - 54, 48, 36, GREEN, radius=11)
    para(c, f"{s.number:02d}", x + 25, y + h - 28, 38,
         size=17, color=colors.white, bold=True)
    para(c, s.title, x + 77, y + h - 19, w - 100,
         size=24, color=INK, bold=True)
    c.setStrokeColor(EDGE)
    c.line(x + 17, y + h - 67, x + w - 17, y + h - 67)
    top = y + h - 81
    width = w - 42
    blocks = [
        ("İŞLEM", s.action, INK),
        ("ALAN / SAKLAMA", s.fields, INK),
        ("BAĞLANTI", s.relation, BLUE),
    ]
    if s.note:
        blocks.append(("SUNUM NOTU", s.note, AMBER))
    for label, body, tint in blocks:
        top = para(c, f"<b>{label}</b>  {body}", x + 21, top, width,
                   size=16 if h < 300 else 18,
                   leading=21 if h < 300 else 24, color=tint)
        top -= 7 if h < 300 else 13
    if top < y + 12:
        raise ValueError(f"Screen {s.number} content overflow by {y + 12 - top:.1f} pt")


def draw_cover(c: canvas.Canvas, image: bytes) -> None:
    slide_base(c, 1, image, "25 ekranı veri modeliyle birlikte oku")
    x, w = 1090, 778
    para(c, "Bu rehber ne gösteriyor?", x, 920, w, size=31, bold=True)
    top = 860
    for num, title, desc in [
        ("01", "Görsel akış", "Ekip mockuplarındaki 25 ekran, solda kaynak sayfa olarak durur."),
        ("02", "Alan karşılığı", "Her ekranın okuduğu/yazdığı gerçek alanlar sağda yazılır."),
        ("03", "İlişki türü", "Gerçek FK, uygulama akışı ve yerel tercih açıkça ayrılır."),
        ("04", "Tam ER", "Son sayfadaki vektör ER şeması tüm bulut sütunlarını içerir."),
    ]:
        rounded(c, x, top - 118, w, 110, colors.white, EDGE, 18)
        rounded(c, x + 20, top - 79, 52, 48, PALE, radius=12)
        para(c, num, x + 29, top - 39, 40, size=22, color=GREEN, bold=True)
        para(c, title, x + 90, top - 26, w - 116, size=21, bold=True)
        para(c, desc, x + 90, top - 57, w - 116, size=16, color=MUTED)
        top -= 132
    rounded(c, x, 184, w, 125, AMBER_PALE, radius=16)
    para(c, "TEMEL KURAL", x + 20, 289, w - 40,
         size=16, color=AMBER, bold=True)
    para(c, "Uygulama yerel veriyi okur. Bulut kopyası yalnızca hesap ve ayrı bulut izniyle oluşur."
         " Görseldeki örnek sayılar gerçek kullanıcı verisi değildir.",
         x + 20, 261, w - 40, size=18, color=INK)


def build() -> None:
    if not SOURCE.exists():
        raise FileNotFoundError(f"Source mockup PDF missing: {SOURCE}")
    if not ER.exists():
        raise FileNotFoundError(f"ER PDF missing: {ER}")
    reader = PdfReader(SOURCE)
    if len(reader.pages) != 10:
        raise ValueError(f"Expected 10 source pages, got {len(reader.pages)}")
    if [s.number for p in range(2, 11) for s in SCREENS[p]] != list(range(1, 26)):
        raise ValueError("Screen list must cover 01-25 exactly in order")

    slide_buf = BytesIO()
    c = canvas.Canvas(slide_buf, pagesize=(W, H), pageCompression=1)
    c.setTitle("Denge - 25 ekran mockup ve veri haritası")
    c.setAuthor("Denge proje ekibi")
    images = [page.images[0].data for page in reader.pages]
    draw_cover(c, images[0])
    c.showPage()

    for source_page in range(2, 11):
        screens = SCREENS[source_page]
        slide_base(c, source_page, images[source_page - 1], GROUPS[source_page])
        x, w = 1090, 778
        top, bottom, gap = 924, 178, 14
        card_h = (top - bottom - gap * (len(screens) - 1)) / len(screens)
        for i, s in enumerate(screens):
            y = top - (i + 1) * card_h - i * gap
            screen_card(c, s, x, y, w, card_h)
        c.showPage()
    c.save()

    slide_buf.seek(0)
    writer = PdfWriter()
    for page in PdfReader(slide_buf).pages:
        writer.add_page(page)
    writer.append(ER)
    writer.add_metadata({
        "/Title": "Denge - 25 ekran mockup ve veri haritası",
        "/Subject": "Mockup, alan, saklama ve gerçek FK eşleştirmesi",
    })
    writer.add_outline_item("01 Kapsam ve okuma kılavuzu", 0)
    for source_page in range(2, 11):
        writer.add_outline_item(f"{source_page:02d} {GROUPS[source_page]}", source_page - 1)
    writer.add_outline_item("11 Tam ER diyagramı", 10)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("wb") as f:
        writer.write(f)
    print(OUTPUT)
    print(f"pages={len(PdfReader(OUTPUT).pages)} screens=25")


if __name__ == "__main__":
    build()
