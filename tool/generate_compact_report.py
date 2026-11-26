"""Build the compact A4 handout with screens and their data on the same sheet."""

from __future__ import annotations

from io import BytesIO
from pathlib import Path

from PIL import Image
from pypdf import PdfReader
from reportlab.lib import colors
from reportlab.lib.pagesizes import landscape, A4
from reportlab.lib.utils import ImageReader, simpleSplit
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from generate_full_er_diagrams import cloud_columns, local_columns
from generate_grouped_mockup_tables import PHONES, union_columns


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "output/pdf/Denge_Proje_Raporu_A4.pdf"
MOCKUP_PDF = ROOT / "mockups/Denge_Ekip_Mockuplari_Kaynak.pdf"
RELATION_IMAGE = ROOT / "docs/report_assets/ekip_iliskiler.png"
LOCAL_IMAGE = ROOT / "docs/report_assets/ekip_yerel_tablolar.jpg"
W, H = landscape(A4)
GREEN = colors.HexColor("#18744a")
DARK = colors.HexColor("#14281d")
MUTED = colors.HexColor("#56685d")
PALE = colors.HexColor("#eaf3ed")
BG = colors.HexColor("#f6f9f6")
LINE = colors.HexColor("#d4e1d8")
ORANGE = colors.HexColor("#a36726")


def fonts() -> None:
    folder = Path("C:/Windows/Fonts")
    pdfmetrics.registerFont(TTFont("ArialTR", str(folder / "arial.ttf")))
    pdfmetrics.registerFont(TTFont("ArialTR-Bold", str(folder / "arialbd.ttf")))


def txt(c: canvas.Canvas, x: float, y: float, value: str, size=9,
        *, bold=False, color=DARK) -> None:
    c.setFont("ArialTR-Bold" if bold else "ArialTR", size)
    c.setFillColor(color)
    c.drawString(x, y, value)


def lines(c: canvas.Canvas, value: str, x: float, y: float, width: float,
          *, size=9, leading=13, color=DARK, bold=False) -> float:
    font = "ArialTR-Bold" if bold else "ArialTR"
    for line in simpleSplit(value, font, size, width):
        txt(c, x, y, line, size, bold=bold, color=color)
        y -= leading
    return y


def base(c: canvas.Canvas, number: int, title: str, subtitle: str = "") -> None:
    c.setFillColor(BG)
    c.rect(0, 0, W, H, fill=1, stroke=0)
    c.setFillColor(GREEN)
    c.rect(0, H - 7, W, 7, fill=1, stroke=0)
    txt(c, 25, H - 33, "DENGE", 11, bold=True, color=GREEN)
    txt(c, 108, H - 33, title, 15, bold=True)
    if subtitle:
        txt(c, 108, H - 50, subtitle, 8, color=MUTED)
    c.setStrokeColor(LINE)
    c.line(25, 33, W - 25, 33)
    txt(c, 25, 20, "Proje raporu  /  Ekran ve veri modeli", 7.5, color=MUTED)
    txt(c, W - 53, 20, f"{number:02d}", 7.5, color=MUTED)


def box(c: canvas.Canvas, x: float, y: float, w: float, h: float,
        *, fill=colors.white) -> None:
    c.setFillColor(fill)
    c.setStrokeColor(LINE)
    c.roundRect(x, y, w, h, 8, stroke=1, fill=1)


def relation(c: canvas.Canvas, value: str) -> None:
    box(c, 25, 43, W - 50, 30, fill=PALE)
    lines(c, value, 36, 61, W - 72, size=8.2, leading=10, color=GREEN, bold=True)


def fit_image(c: canvas.Canvas, image: Image.Image, x: float, y: float,
              w: float, h: float) -> None:
    iw, ih = image.size
    scale = min(w / iw, h / ih)
    dw, dh = iw * scale, ih * scale
    c.drawImage(ImageReader(image), x + (w - dw) / 2, y + (h - dh) / 2,
                width=dw, height=dh)


def phone(c: canvas.Canvas, pages: list[Image.Image], n: int,
          x: float, y: float, w: float, h: float) -> None:
    data = PHONES[n]
    image = pages[data.page - 1].crop(data.box)
    fit_image(c, image, x + 2, y + 17, w - 4, h - 18)
    title = f"{n:02d}  {data.title}"
    size = 7.4
    while size > 5.5 and pdfmetrics.stringWidth(title, "ArialTR-Bold", size) > w:
        size -= 0.2
    txt(c, x, y + 4, title, size, bold=True, color=GREEN)


def phones(c: canvas.Canvas, pages: list[Image.Image], numbers: list[int]) -> None:
    box(c, 25, 84, 239, 445)
    txt(c, 37, 509, "EKRANLAR", 8, bold=True, color=GREEN)
    if len(numbers) == 1:
        phone(c, pages, numbers[0], 58, 102, 172, 390)
    elif len(numbers) == 2:
        for i, n in enumerate(numbers):
            phone(c, pages, n, 37 + i * 111, 106, 104, 385)
    elif len(numbers) == 3:
        for i, n in enumerate(numbers):
            phone(c, pages, n, 38 + i * 73, 149, 68, 330)
    else:
        raise ValueError("At most three screens per sheet")


def table(c: canvas.Canvas, name: str, x: float, top: float, w: float,
          h: float, cloud: dict, local: dict,
          used: dict[str, str] | None = None) -> None:
    y = top - h
    box(c, x, y, w, h)
    c.setFillColor(GREEN)
    c.roundRect(x, top - 27, w, 27, 8, fill=1, stroke=0)
    txt(c, x + 11, top - 18, name, 10, bold=True, color=colors.white)
    headers = [("ALAN", .02), ("SQLite", .39), ("PostgreSQL", .58),
               ("ROL", .84), ("EKRAN", .91)]
    for header, ratio in headers:
        txt(c, x + 9 + w * ratio, top - 43, header, 6.9,
            bold=True, color=GREEN)
    rows = union_columns(name.removeprefix("public."), cloud, local)
    row_h = (h - 54) / len(rows)
    for i, (field, sqlite, postgres, role) in enumerate(rows):
        row_top = top - 50 - i * row_h
        if i % 2 == 0 or (used and field in used):
            c.setFillColor(PALE if used and field in used else BG)
            c.rect(x + 5, row_top - row_h + 1, w - 10, row_h, fill=1, stroke=0)
        size = min(7.4, max(6.1, row_h * .57))
        baseline = row_top - row_h * .70
        txt(c, x + 9, baseline, field, size,
            bold=bool(used and field in used))
        txt(c, x + 9 + w * .39, baseline, sqlite, size - .3, color=MUTED)
        txt(c, x + 9 + w * .58, baseline, postgres, size - .3, color=MUTED)
        txt(c, x + 9 + w * .84, baseline, role, size - .3,
            bold=bool(role), color=GREEN)
        if used and field in used:
            txt(c, x + 9 + w * .91, baseline, used[field], size - .4,
                color=GREEN, bold=True)


def card(c: canvas.Canvas, x: float, top: float, w: float, h: float,
         heading: str, body: str, *, note: str = "") -> None:
    box(c, x, top - h, w, h)
    txt(c, x + 12, top - 23, heading, 10, bold=True, color=GREEN)
    y = lines(c, body, x + 12, top - 43, w - 24, size=9, leading=14)
    if note:
        lines(c, note, x + 12, y - 8, w - 24, size=8.2,
              leading=12, color=MUTED)


def group(c: canvas.Canvas, pages: list[Image.Image], number: int,
          title: str, screen_nums: list[int],
          cards: list[tuple[str, str, str]], relationship: str) -> None:
    base(c, number, title, "Mockup, kullanılan alanlar ve veri bağlantısı")
    phones(c, pages, screen_nums)
    total = 445
    gap = 10
    h = (total - gap * (len(cards) - 1)) / len(cards)
    top = 529
    for head, body, note in cards:
        card(c, 277, top, W - 302, h, head, body, note=note)
        top -= h + gap
    relation(c, relationship)
    c.showPage()


def main() -> None:
    fonts()
    source = PdfReader(str(MOCKUP_PDF))
    source_pages = [Image.open(BytesIO(p.images[0].data)).convert("RGB")
                    for p in source.pages]
    assert len(source_pages) == 10
    cloud, local = cloud_columns(), local_columns()
    output = OUTPUT
    output.parent.mkdir(parents=True, exist_ok=True)
    c = canvas.Canvas(str(output), pagesize=(W, H), pageCompression=1)
    c.setTitle("Denge - Proje Raporu")
    c.setSubject("A4 basılı ekran ve veri modeli raporu")

    # 01: deliberately blank cover.
    c.showPage()

    base(c, 2, "Tasarım, veri modeli ve uygulama", "9 Kasım 2026  |  Basılı çalışma özeti")
    card(c, 25, 527, W - 50, 104, "Projenin amacı",
         "Denge, yemek, su ve kilo kayıtlarını günlük hedeflerle birlikte izleyen bir mobil uygulamadır. "
         "Kullanıcı kayıt olur, sağlık onayını verir, hedefini belirler ve günlüğüne yiyecek ekler. "
         "Bu raporda ekran mockupları, gerçek veri alanları ve uygulama durumu birlikte gösterilir.")
    card(c, 25, 413, 385, 243, "Veri nerede tutuluyor?",
         "Günlük, su, kilo ve özel yiyecek kayıtları telefonda Drift/SQLite tablolarındadır. "
         "Profil, hedef, alerji, rıza ve cihaz tercihleri SharedPreferences içindedir. "
         "Supabase Auth hesabı yönetir. Kullanıcı ayrıca bulut izni verirse profil ve kayıtların kopyası PostgreSQL tablolarına eşitlenir.",
         note="Kayıt olmak, tek başına sağlık verilerinin buluta yedeklenmesi anlamına gelmez.")
    card(c, 421, 413, W - 446, 243, "Bu rapor nasıl okunur?",
         "Soldaki numaralı görseller ekran mockuplarıdır. Sağda uygulamanın sahip olduğu tabloların tüm alanları, cihaz ve bulut veri türleri ile PK/FK rolleri yer alır. auth.users için yalnız uygulamayla ilgili alanlar gösterilir. "
         "Yeşil satırlar o ekranda kullanılan alanları gösterir. Aynı tablonun tam listesi bir kez verilir; sonraki sayfalarda alan adlarına ve ilk tablo sayfasına atıf yapılır.",
         note="Ekip çizimleri ilişkiyi açıklayan görsel kaynaktır; veri türlerinde esas alınan kaynak mevcut kod ve migration dosyalarıdır.")
    relation(c, "Kullanıcı akışı: Kayıt → Kurulum → Günlük → Yiyecek seçimi → İlerleme / Profil → Ayarlar ve bulut")
    c.showPage()

    base(c, 3, "İlişkilerin genel görünümü", "Ekip çizimi ve kullanıcı akışı")
    diagram = Image.open(RELATION_IMAGE).convert("RGB")
    box(c, 25, 117, W - 50, 411)
    fit_image(c, diagram, 34, 186, W - 68, 334)
    phone(c, source_pages, 1, 39, 125, 90, 116)
    lines(c, "Bu ekip çizimi ilişkileri özetler. auth.users.id ile beş public tablonun user_id alanı arasında gerçek FK vardır. "
          "RECIPE, FOOD_ITEM, FOOD_CATEGORY ve FAVORITE_RECIPE uygulama kataloğu veya tercihleridir; mevcut SQL tabloları değildir. "
          "custom_foods → food_log_entries kaynak bağı da SQL FK değildir. Tam alan ve türler sonraki sayfalarda doğrulanmıştır.",
          145, 168, W - 190, size=8.8, leading=13)
    relation(c, "Tam alan ve türler: auth.users / profiles s.04; food_log_entries s.06; water_logs / weight_entries s.07; custom_foods s.09; sync_state s.14")
    c.showPage()

    base(c, 4, "Kayıt ve alerjenler", "02 Hesap oluştur  ·  03 Alerjiler ve onay")
    phones(c, source_pages, [2, 3])
    table(c, "auth.users", 277, 529, W - 302, 100, cloud, local,
          {"id": "02", "email": "02", "encrypted_password": "02"})
    table(c, "public.profiles", 277, 418, W - 302, 334, cloud, local,
          {"name": "02", "email": "02", "allergies": "03", "allergy_note": "03",
           "consent_version": "03", "consent_at": "03"})
    relation(c, "profiles.user_id [PK/FK] → auth.users.id [PK]. Parola özeti Auth içinde; açık parola profil tablosuna yazılmaz.")
    c.showPage()

    group(c, source_pages, 5, "Kurulum ve hedef", [4, 5, 6], [
        ("Profil ve hedef alanları", "profiles: activity_level, weight_goal, goal_weight_kg, weekly_pace_kg, weight_kg, calorie_goal, protein_goal_g, carbs_goal_g, fat_goal_g.",
         "Ad, yaş, boy ve cinsiyet profilin diğer alanlarıdır. Tam profiles tablosu s.04."),
        ("İlk kilo ölçümü", "Kurulum tamamlanınca ilk ölçüm weight_entries.date, kg ve measured_at alanlarına kaydedilir.",
         "Tam weight_entries tablosu s.07. Sonuç ekranındaki hedef sayıları profil verisinden hesaplanır."),
    ], "Bulutta profiles.user_id ve weight_entries.user_id → auth.users.id [FK]; yerel profilde SQL FK yoktur.")

    base(c, 6, "Ana sayfa ve beslenme günlüğü", "07 Ana sayfa  ·  09 Günlük")
    phones(c, source_pages, [7, 9])
    table(c, "public.food_log_entries", 277, 529, W - 302, 420, cloud, local,
          {k: "07,09" for k in "date meal food_name serving_label amount kcal protein_g carbs_g fat_g".split()})
    relation(c, "food_log_entries.user_id → auth.users.id [FK]. Günlük toplamları bu satırlardan hesaplanır; ayrı özet tablosu yoktur.")
    c.showPage()

    base(c, 7, "Su takibi ve ilerleme", "08 Su takibi  ·  15 İlerleme")
    phones(c, source_pages, [8, 15])
    table(c, "public.water_logs", 277, 529, W - 302, 190, cloud, local,
          {"date": "08,15", "glasses": "08,15"})
    table(c, "public.weight_entries", 277, 329, W - 302, 245, cloud, local,
          {"date": "15", "kg": "15", "measured_at": "15"})
    relation(c, "Her iki bulut tablosunda user_id → auth.users.id [FK]. Su yüzdesi ve kilo grafiği kayıtlardan hesaplanır.")
    c.showPage()

    base(c, 8, "Yerel kayıtların ekip çizimi", "Verilen ikinci görsel: su, kilo, özel yiyecek ve eşitleme")
    phones(c, source_pages, [8, 15])
    local_image = Image.open(LOCAL_IMAGE).convert("RGB")
    top_part = local_image.crop((0, 0, local_image.width, 740))
    box(c, 277, 84, W - 302, 445)
    fit_image(c, top_part, 285, 122, W - 318, 392)
    relation(c, "Yerel Drift tablolarında user_id yoktur. Türlerin tam karşılığı: water_logs ve weight_entries s.07; custom_foods s.09; sync_state s.14.")
    c.showPage()

    base(c, 9, "Yiyecek arama ve özel yiyecek", "10 Yiyecek ara  ·  11 Yiyecek detayı")
    phones(c, source_pages, [10, 11])
    table(c, "public.custom_foods", 277, 529, W - 302, 445, cloud, local,
          {k: "10,11" for k in "name brand serving_label category".split()})
    relation(c, "custom_foods.user_id → auth.users.id [FK]. Kod içi katalog ayrı SQL tablosu değildir.")
    c.showPage()

    group(c, source_pages, 10, "Özel yiyecek ve barkod", [12, 13, 14], [
        ("Özel yiyecek kaydı", "12 numarada girilen ad, marka, porsiyon, kalori, makrolar ve kategori custom_foods tablosuna yazılır. Barkodla eklenen üründe barcode alanı da kullanılabilir.",
         "Tam custom_foods tablosu s.09."),
        ("Tarama ve öğüne ekleme", "13–14 numarada barkod önce custom_foods.barcode, sonra kod içi örnek katalog ve Open Food Facts üzerinden aranır. Tarama tek başına günlük kaydı oluşturmaz; porsiyon ve öğün onaylanınca food_log_entries satırı yazılır.",
         "source_ref barkod metni veya özel yiyecek kimliğidir; SQL yabancı anahtarı değildir. Tam günlük tablosu s.06."),
    ], "Gerçek FK: custom_foods.user_id ve food_log_entries.user_id → auth.users.id. source_ref → custom_foods.id yalnız uygulama düzeyinde.")

    base(c, 11, "Yerel günlük kaydı çizimi", "Verilen ikinci görsel: özel yiyecek ve yemek günlüğü")
    phones(c, source_pages, [12, 14])
    bottom_part = local_image.crop((0, 720, local_image.width, local_image.height))
    box(c, 277, 84, W - 302, 445)
    fit_image(c, bottom_part, 285, 100, W - 318, 414)
    relation(c, "Çizimdeki source_ref bağlantısı SQL FK değildir; günlüğe ekleme sırasında ad, porsiyon ve besin değerleri satıra kopyalanır.")
    c.showPage()

    group(c, source_pages, 12, "Tarifler", [16, 17], [
        ("Tarif listesi ve detay", "Tarifler uygulama kodundaki katalogdan okunur. Tarif ve malzemeler için mevcut SQL tablosu yoktur.",
         "Favoriler cihazdaki SharedPreferences içinde favorite_recipes anahtarıyla saklanır."),
        ("Günlüğe ekleme", "Bir tarif eklendiğinde food_log_entries tablosunda tarih, öğün, ad, porsiyon, kalori ve makro alanları yazılır. source değeri recipe olur.",
         "Tam tablo s.06. Tarif ile yemek kaydı arasında SQL FK tanımlı değildir."),
    ], "Tarif → food_log_entries oku uygulama işlemidir; katalog veya favori için ayrı yabancı anahtar yoktur.")

    group(c, source_pages, 13, "Profil ve hedefler", [18, 19], [
        ("Profil", "Ad, e-posta, mevcut kilo, hedef kilo ve kalori hedefi profiles alanlarından gelir. Kilo geçmişi weight_entries kayıtlarından okunur.",
         "Tam profiles s.04; tam weight_entries s.07."),
        ("İstatistikler ve hedef güncelleme", "Seri, kayıt yapılan gün sayısı ve rozet durumu günlük veriden hesaplanır. Hedef yönü, hedef kilo, haftalık hız ve makro hedefleri profiles alanlarına kaydedilir.",
         "Rozet veya seri için ayrı SQL tablosu yoktur."),
    ], "Bulut kopyasında profiles.user_id ve weight_entries.user_id → auth.users.id [FK].")

    base(c, 14, "Bildirimler, ayarlar ve bulut", "20 Bildirimler  ·  21 Ayarlar  ·  22 Bulut yedekleme")
    phones(c, source_pages, [20, 21, 22])
    card(c, 277, 529, W - 302, 133, "Cihaz tercihleri · SharedPreferences",
         "notification_settings içinde öğün ve su hatırlatıcıları ile saat/ara değerleri tutulur. theme_mode, locale, text_scale ve reduce_motion cihaz tercihleridir. Bunlar için ayrı SQL tablosu yoktur.")
    table(c, "sync_state", 277, 385, W - 302, 106, cloud, local,
          {"entity": "22", "pulled_until": "22"})
    card(c, 277, 268, W - 302, 184, "Bulut kopyası ve izin",
         "Bulut onayı SharedPreferences içinde cloud_consent_version ve cloud_consent_at ile tutulur. "
         "İzin varsa profiles, food_log_entries, water_logs, weight_entries ve custom_foods buluta eşitlenir. "
         "Yerel sync_state her varlığın son çekme imlecini saklar.",
         note="Beş public tablonun user_id alanı auth.users.id'ye gerçek FK'dir. sync_state yerel tablosunda FK yoktur.")
    relation(c, "Hesap Supabase Auth tarafından yönetilir; cihaz ayarları ile bulut yedekleme onayı ayrı kayıtlardır.")
    c.showPage()

    group(c, source_pages, 15, "Koyu tema görünümleri", [23, 24, 25], [
        ("Aynı verinin görsel varyantları", "23 Ana sayfa, 24 Su takibi ve 25 Günlük ekranları açık temadaki karşılıklarıyla aynı veri modelini kullanır.",
         "23 → profiles, food_log_entries, water_logs. 24 → water_logs. 25 → food_log_entries ve profiles."),
        ("Yeni tablo gerekmiyor", "Tema seçimi cihazdaki theme_mode tercihiyle yönetilir. Koyu tema, yemek veya su için yeni tablo oluşturmaz.",
         "Tam alanlar: profiles s.04; food_log_entries s.06; water_logs s.07."),
    ], "Tema görünümleri için ekran–tablo eşleşmesi değişmez.")

    base(c, 16, "Uygulama durumu ve açık işler", "Kod ve görsellerin birlikte değerlendirilmesi")
    card(c, 25, 529, 383, 166, "Yapılan uygulama çalışmaları",
         "Kayıt formundaki alerjen seçimi sağlık onayına taşındı. Hedef belirleme ve sonuç akışı düzenlendi. Ana sayfa toplamları ve haftalık seri gerçek kayıtlardan hesaplanıyor; kısayollar ilgili sekmeleri açıyor.")
    card(c, 419, 529, W - 444, 166, "Doğrulama",
         "9 Kasım 2026: flutter analyze --no-pub sorun bulmadı. flutter test --no-pub ile 281 test geçti. Bunlar kod ve otomatik arayüz testleridir; kamera kullanan barkod ve fotoğraf akışları gerçek cihazda ayrıca denenmelidir.")
    card(c, 25, 352, W - 50, 173, "Açık çalışmalar ve sunum notu",
         "Buluttan geri çekme, hesap kapatırken yerel veriyi temizleme ve nihai aydınlatma metni tamamlanmış olarak gösterilmemelidir. "
         "Mockuplardaki sayılar örnek veridir; her ekran bire bir uygulanmış ekran görüntüsü değildir. "
         "Özellikle kayıt, sağlık onayı ve bulut onayı uygulamada ayrı adımlardır.",
         note="Alan ve tür kaynakları: supabase/migrations/*.sql, lib/data/db/tables.dart, drift_schemas/app_database/drift_schema_v2.json; ekran kaynakları: mockups/Denge_Ekip_Mockuplari_Kaynak.pdf.")
    relation(c, "Sunumda kullanılacak ayrım: gerçek FK bağlantısı, uygulama düzeyi kaynak bağı ve hesaplanan değerler birbirinden farklıdır.")
    c.showPage()

    c.save()
    reader = PdfReader(str(output))
    assert len(reader.pages) == 16
    assert not reader.pages[0].extract_text().strip()
    print(f"Created {output} ({len(reader.pages)} A4 pages)")


if __name__ == "__main__":
    main()
