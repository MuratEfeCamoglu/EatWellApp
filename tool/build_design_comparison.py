"""Build the A4 landscape before/after report from captured Flutter screens."""
from pathlib import Path
import json

from PIL import Image
from reportlab.lib import colors
from reportlab.lib.pagesizes import landscape, A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas
from reportlab.platypus import Paragraph

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'output/design-comparison'
DEST = ROOT / 'output/pdf/Denge_Eski_Yeni_Tasarim_Karsilastirmasi.pdf'

SCREENS = [
    ('home', 'Ana sayfa', 'Kartlar cam yüzeylere dönüştü. Ekleme düğmesi alt menüden ayrıldı.'),
    ('diary', 'Günlük', 'Tarih şeridi, öğün kartları ve ekleme kontrolleri ortak cam diliyle düzenlendi.'),
    ('progress', 'İlerleme', 'Dönem seçimi cam yüzeyli. Kilo güncelleme kalemi kartın sağ üstünde sabit.'),
    ('profile', 'Profil', 'Profil özeti, hedef kartı ve menü grupları ortak cam yüzeye taşındı.'),
    ('recipes', 'Tarifler', 'Arama, kategori filtreleri ve fotoğraf üzerindeki bilgi alanları yenilendi.'),
    ('recipe_detail', 'Tarif ayrıntısı', 'Geri ve favori kontrolleriyle bilgi kartları cam tasarıma uyarlandı.'),
    ('food_detail', 'Yiyecek ayrıntısı', 'Porsiyonun artı/eksi kontrolleri aynı stile getirildi. Öğün seçimi yenilendi.'),
    ('settings', 'Ayarlar', 'Ayar grupları ve seçenekler ortak cam bileşenlerini kullanıyor.'),
    ('weight_dialog', 'Kilo güncelleme', 'Numaralı yatay tartı, sabit ok ve 0,1 kg adımlar. Sayıya dokunarak elle giriş.'),
    ('calendar', 'Tarih seçimi', 'Cam takvim paneli. Ay ve gün adları Türkçe, tarih aralığı korunuyor.'),
    ('time_picker', 'Bildirim saati', 'Saat ve dakika kaydırmalı sütunlardan seçiliyor. Ortadaki cam bant seçimi belirtiyor.'),
    ('meal_sheet', 'Öğün seçimi', 'Standart alt panelin yerini kenarlardan ayrılan, yuvarlatılmış cam panel aldı.'),
    ('confirm', 'Silme onayı', 'Onay ve iptal davranışı korunarak ortak cam pencereye geçildi.'),
    ('privacy', 'KVKK metni', 'Metin, aynı cam alt panel içinde kaydırılarak okunuyor.'),
    ('photo_sheet', 'Fotoğraf eşleşmeleri', 'Fotoğraftan önerilen yiyecekler ortak cam panel içinde gösteriliyor.'),
    ('setup_height', 'Kurulum: boy', 'Numaralı cetvel, sabit ok ve kaydırmalı seçim. Küçük ekranda içerik kaydırılabiliyor.'),
    ('setup_weight', 'Kurulum: kilo', 'Kilo seçimi de ortak numaralı cetveli kullanıyor. Birim gösterimi korunuyor.'),
]

INK = colors.HexColor('#14201A')
MUTED = colors.HexColor('#64736A')
GREEN = colors.HexColor('#1F7A48')
LINE = colors.HexColor('#DAE3DD')

def picture(canvas, path, x, y, width, height):
    with Image.open(path) as source:
        actual_width, actual_height = source.size
    scale = min(width / actual_width, height / actual_height)
    w, h = actual_width * scale, actual_height * scale
    px, py = x + (width - w) / 2, y + height - h
    canvas.setFillColor(colors.white)
    canvas.setStrokeColor(LINE)
    canvas.setLineWidth(0.6)
    canvas.roundRect(px - 0.5, py - 0.5, w + 1, h + 1, 8, fill=1, stroke=1)
    canvas.saveState()
    clip = canvas.beginPath()
    clip.roundRect(px, py, w, h, 8)
    canvas.clipPath(clip, stroke=0)
    canvas.drawImage(str(path), px, py, width=w, height=h, mask='auto')
    canvas.restoreState()

def main():
    for name, filename in [('Denge', 'Nunito-Regular.ttf'), ('Denge-Bold', 'Nunito-Bold.ttf')]:
        pdfmetrics.registerFont(TTFont(name, str(ROOT / 'assets/fonts' / filename)))
    manifest = json.loads((SOURCE / 'capture_manifest.json').read_text(encoding='utf-8'))
    missing = [f'{side}/{id}.png' for id, _, _ in SCREENS for side in ['before', 'after']
               if not (SOURCE / side / f'{id}.png').is_file()]
    if missing:
        raise FileNotFoundError(', '.join(missing))
    DEST.parent.mkdir(parents=True, exist_ok=True)
    canvas = Canvas(str(DEST), pagesize=landscape(A4), pageCompression=1)
    canvas.setTitle('Denge - Eski ve yeni tasarım karşılaştırması')
    canvas.setAuthor('Denge Projesi')
    canvas.setCreator('Denge')
    W, H = landscape(A4)
    margin, gap = 30.0, 28.0
    group_width = (W - 2 * margin - gap) / 2
    phone_gap = 14.0
    phone_width = (group_width - phone_gap) / 2
    phone_height = phone_width * 1688 / 780
    image_top = H - 108
    image_bottom = image_top - phone_height
    page_count = (len(SCREENS) + 1) // 2
    caption = ParagraphStyle('caption', fontName='Denge', fontSize=8.4,
                             leading=11.2, textColor=MUTED)

    def group(screen, x):
        id, title, text = screen
        canvas.setFillColor(INK)
        canvas.setFont('Denge-Bold', 12)
        canvas.drawString(x, H - 79, title)
        for i, (side, label, color) in enumerate([
            ('before', 'ESKİ TASARIM', MUTED), ('after', 'YENİ TASARIM', GREEN)
        ]):
            sx = x + i * (phone_width + phone_gap)
            canvas.setFillColor(color)
            canvas.setFont('Denge-Bold', 8)
            canvas.drawString(sx, H - 96, label)
            picture(canvas, SOURCE / side / f'{id}.png', sx, image_bottom,
                    phone_width, phone_height)
        paragraph = Paragraph(text, caption)
        _, ph = paragraph.wrap(group_width, 40)
        paragraph.drawOn(canvas, x, image_bottom - 12 - ph)

    for page in range(page_count):
        first = SCREENS[page * 2]
        second = SCREENS[page * 2 + 1] if page * 2 + 1 < len(SCREENS) else None
        canvas.setFillColor(INK)
        canvas.setFont('Denge-Bold', 16)
        canvas.drawString(margin, H - 28, 'Denge | Tasarım karşılaştırması')
        canvas.setFont('Denge', 8.7)
        canvas.setFillColor(MUTED)
        canvas.drawString(margin, H - 45,
                          'Aynı ekran, aynı örnek veriler. Her bölümde solda eski, sağda yeni görünüm.')
        canvas.drawRightString(W - margin, H - 28, f'{page + 1} / {page_count}')
        canvas.setStrokeColor(LINE)
        canvas.setLineWidth(0.6)
        canvas.line(margin, H - 57, W - margin, H - 57)
        canvas.line(W / 2, 62, W / 2, H - 70)
        group(first, margin)
        if second:
            group(second, margin + group_width + gap)
        else:
            # These are direct emulator captures, deliberately labelled as
            # verification views rather than another before/after comparison.
            x = margin + group_width + gap
            canvas.setFillColor(INK)
            canvas.setFont('Denge-Bold', 12)
            canvas.drawString(x, H - 79, 'Emülatör: güncel görünüm')
            for i, (file, label) in enumerate([
                ('denge-weight-glass.png', 'KİLO PANELİ'),
                ('denge-calendar-glass.png', 'TARİH PANELİ'),
            ]):
                sx = x + i * (phone_width + phone_gap)
                canvas.setFillColor(GREEN)
                canvas.setFont('Denge-Bold', 8)
                canvas.drawString(sx, H - 96, label)
                picture(canvas, SOURCE / 'emulator' / file, sx, image_bottom,
                        phone_width, phone_height)
            p = Paragraph('Doğrudan Android emülatöründen alınan görüntüler. '
                          'Bu iki görüntüde emülatördeki mevcut profil kullanılmıştır.', caption)
            _, ph = p.wrap(group_width, 40)
            p.drawOn(canvas, x, image_bottom - 12 - ph)
        canvas.setFont('Denge', 7.2)
        canvas.setFillColor(MUTED)
        canvas.drawString(margin, 24,
            f"Eski sürüm: {manifest['before_commit'][:7]}  |  Kontrollü Flutter görüntüleri  |  "
            'Görseller özgün çözünürlükleriyle yerleştirilmiştir.')
        canvas.bookmarkPage(f'page-{page + 1}')
        canvas.addOutlineEntry(first[1] + (' / ' + second[1] if second else ' / Emülatör'),
                               f'page-{page + 1}', level=0)
        canvas.showPage()
    canvas.save()
    print(json.dumps({'pdf': str(DEST), 'pages': page_count, 'comparisons': len(SCREENS),
                      'bytes': DEST.stat().st_size}, ensure_ascii=False))

if __name__ == '__main__':
    main()
