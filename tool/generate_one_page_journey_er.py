"""One-page, vector ER poster for the Denge mockup journey.

Application-owned columns come from the checked-in Supabase migration and
Drift schema v2. Supabase-managed auth.users is explicitly a selected-fields
reference, because this repository does not own that table definition.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from generate_full_er_diagrams import cloud_columns, local_columns


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output" / "pdf" / "Denge_Tek_Sayfa_Kullanici_Akisi_ER.pdf"
W, H = 4650, 2384  # Wide, one-page vector poster with room for table arrows.

BG = HexColor("#F5F8F4")
INK = HexColor("#16271E")
MUTED = HexColor("#506458")
GREEN = HexColor("#177747")
GREEN_PALE = HexColor("#E6F3EB")
BLUE = HexColor("#27699B")
BLUE_PALE = HexColor("#E8F2FA")
ORANGE = HexColor("#B6692E")
ORANGE_PALE = HexColor("#FFF2E5")
EDGE = HexColor("#C9D9CE")
WHITE = HexColor("#FFFFFF")

FONT_DIR = Path("C:/Windows/Fonts")
pdfmetrics.registerFont(TTFont("Segoe", str(FONT_DIR / "segoeui.ttf")))
pdfmetrics.registerFont(TTFont("Segoe-Bold", str(FONT_DIR / "segoeuib.ttf")))


class Drawing:
    def __init__(self, target: Path) -> None:
        self.pdf = canvas.Canvas(str(target), pagesize=(W, H), pageCompression=1)
        self.pdf.setTitle("Denge - Tek Sayfa Kullanıcı Akışı ve Tam ER Diyagramı")
        self.pdf.setAuthor("Denge proje şeması")

    def rect(self, x: float, y: float, w: float, h: float, fill, radius=12,
             stroke=None, stroke_width=1.5) -> None:
        c = self.pdf
        c.setLineWidth(stroke_width)
        c.setFillColor(fill)
        c.setStrokeColor(stroke or fill)
        c.roundRect(x, H-y-h, w, h, radius, fill=1, stroke=bool(stroke))

    def line(self, points: list[tuple[float, float]], color, width=2.5,
             dash=None) -> None:
        c = self.pdf
        c.saveState()
        c.setStrokeColor(color)
        c.setLineWidth(width)
        c.setLineCap(1)
        c.setLineJoin(1)
        if dash:
            c.setDash(dash)
        path = c.beginPath()
        path.moveTo(points[0][0], H-points[0][1])
        for x, y in points[1:]:
            path.lineTo(x, H-y)
        c.drawPath(path)
        c.restoreState()

    def arrow(self, x: float, y: float, color, up=False, size=9) -> None:
        c = self.pdf
        c.setFillColor(color)
        p = c.beginPath()
        if up:
            coords = ((x, H-y-size), (x-size*.9, H-y+size*.55),
                      (x+size*.9, H-y+size*.55))
        else:
            coords = ((x+size, H-y), (x-size*.55, H-y+size*.9),
                      (x-size*.55, H-y-size*.9))
        p.moveTo(*coords[0])
        p.lineTo(*coords[1])
        p.lineTo(*coords[2])
        p.close()
        c.drawPath(p, stroke=0, fill=1)

    def text(self, x: float, y: float, value: str, size: float,
             color=INK, bold=False, max_width: float | None = None,
             align="left") -> None:
        c = self.pdf
        name = "Segoe-Bold" if bold else "Segoe"
        if max_width is not None:
            while pdfmetrics.stringWidth(value, name, size) > max_width and size > 10:
                size -= 0.3
        c.setFont(name, size)
        c.setFillColor(color)
        if align == "center":
            c.drawCentredString(x, H-y, value)
        elif align == "right":
            c.drawRightString(x, H-y, value)
        else:
            c.drawString(x, H-y, value)

    def card(self, x: float, y: float, w: float, h: float, title: str,
             columns: list[tuple[str, str, str]], *, cloud: bool,
             screens: str = "", note: str = "") -> None:
        accent = GREEN if cloud else BLUE
        self.rect(x, y, w, h, WHITE, radius=15, stroke=EDGE, stroke_width=1.6)
        self.rect(x, y, w, 64, accent, radius=15)
        self.rect(x, y+40, w, 24, accent, radius=0)
        self.text(x+22, y+41, title, 25, WHITE, True, w-40)
        self.text(x+22, y+86, screens or note, 15.3, MUTED, max_width=w-42)
        self.line([(x+18, y+101), (x+w-18, y+101)], EDGE, 1)
        row_gap = 30.7 if cloud else 27.6
        start = y+130
        for i, (field, kind, key) in enumerate(columns):
            line_y = start+i*row_gap
            if i % 2 == 0:
                self.rect(x+12, line_y-20, w-24, row_gap, BG, radius=3)
            if key:
                self.rect(x+14, line_y-17, 58 if key == "PK/FK" else 35,
                          21, GREEN_PALE if cloud else BLUE_PALE, radius=4)
                self.text(x+21, line_y-2, key, 10.5, accent, True)
            field_x = x+(82 if key == "PK/FK" else 60 if key else 24)
            self.text(field_x, line_y, field, 16.5, INK,
                      max_width=x+w-200-field_x)
            self.text(x+w-19, line_y, kind, 15.2, MUTED,
                      max_width=180, align="right")


def main() -> None:
    cloud = cloud_columns()
    local = local_columns()
    assert set(cloud) == {"profiles", "weight_entries", "water_logs", "custom_foods", "food_log_entries"}
    assert set(local) == {"sync_state", "weight_entries", "water_logs", "custom_foods", "food_log_entries"}
    OUT.parent.mkdir(parents=True, exist_ok=True)
    p = Drawing(OUT)
    p.rect(0, 0, W, H, BG, radius=0)

    p.text(50, 73, "Denge | İlk girişten ilerlemeye: tek sayfada tam ER ve ekran akışı",
           43, INK, True)
    p.text(52, 114, "Tablo ortasındaki mavi oklar = örnek ekran/işlem sırası (FK değil); yeşil = gerçek FK; turuncu = kod eşleşmesi",
           21, MUTED)

    xs = [105+i*770 for i in range(6)]
    step_titles = [
        ("A", "Kayıt", "auth.users: e-posta + parola özeti"),
        ("B", "Profil + hedef", "profiles: ad, alerji, rıza, hedef"),
        ("C", "İlk kilo", "weight_entries: ilk ölçüm"),
        ("D", "Ana sayfa / su", "water_logs: günlük bardak"),
        ("E", "Özel yiyecek / barkod", "custom_foods: ürün veya katalog"),
        ("F", "Porsiyon + öğün", "food_log_entries: günlük satırı"),
    ]
    for i, ((num, title, detail), x) in enumerate(zip(step_titles, xs)):
        p.rect(x, 160, 590, 128, GREEN_PALE, radius=16)
        p.text(x+17, 195, num, 24, GREEN, True)
        p.text(x+68, 195, title, 20.2, INK, True, 500)
        p.text(x+18, 234, detail, 16.2, MUTED, max_width=550)

    p.text(50, 337, "BULUT | Supabase PostgreSQL", 27, GREEN, True)
    p.text(505, 337, "Tam public tablo alanları; auth.users Supabase yönetiminde", 17, MUTED)
    cloud_y, cloud_h, cw = 372, 904, 590
    auth = [
        ("id", "UUID", "PK"),
        ("email", "VARCHAR(255)?", ""),
        ("encrypted_password", "VARCHAR(255)?", "HASH"),
        ("created_at", "TIMESTAMPTZ?", ""),
    ]
    p.card(xs[0], cloud_y, cw, cloud_h, "auth.users *", auth,
           cloud=True, screens="02 Kayıt | 09 Profil")
    p.rect(xs[0]+20, 625, cw-40, 230, GREEN_PALE, radius=12)
    for j, s in enumerate([
        "* Supabase yönetimli tablo.",
        "Bu repo bu tabloyu oluşturmaz.",
        "Yalnız akışla ilgili alanlar çizildi.",
        "Parola özeti Auth içinde tutulur;",
        "düz parola uygulama tablosunda yok.",
    ]):
        p.text(xs[0]+39, 668+j*38, s, 17.7, INK if j == 0 else MUTED,
               bold=j == 0, max_width=cw-72)

    cloud_layout = [
        (1, "public.profiles", "02 Kayıt | 03 Hedef | 04 Ana | 08-09 Sonuç", "profiles"),
        (2, "public.weight_entries", "03 İlk ölçüm | 08 İlerleme | 09 Profil", "weight_entries"),
        (3, "public.water_logs", "04 Ana | 08 İlerleme | 09 Profil", "water_logs"),
        (4, "public.custom_foods", "06 Özel | 10 Arama | 11 Barkod", "custom_foods"),
        (5, "public.food_log_entries", "04-05 Günlük | 07 Tarif | 12 Öğün | 08-09 Sonuç", "food_log_entries"),
    ]
    for idx, title, screens, name in cloud_layout:
        p.card(xs[idx], cloud_y, cw, cloud_h, title, cloud[name],
               cloud=True, screens=screens)

    # The requested reading order is carried by arrows at the vertical
    # midpoint of each table, attached to the middle of neighboring sides.
    flow_y = cloud_y+cloud_h/2
    for i in range(5):
        p.text((xs[i]+cw+xs[i+1])/2, flow_y-35, "SONRA",
               17, BLUE, True, align="center")
        p.line([(xs[i]+cw, flow_y), (xs[i+1]-22, flow_y)], BLUE, 12)
        p.arrow(xs[i+1]-22, flow_y, BLUE, size=22)

    # The relationship rail starts at auth.users.id and reaches every public
    # table's user_id. The profile branch alone is one-to-zero-or-one.
    rail_y = 1353
    p.line([(xs[0]+cw/2, cloud_y+cloud_h), (xs[0]+cw/2, rail_y),
            (xs[5]+cw/2, rail_y)], GREEN, 4)
    p.text(xs[0]+cw/2, 1310, "auth.users.id [PK]", 16, GREEN, True, align="center")
    for idx, title, _, name in cloud_layout:
        cx = xs[idx]+cw/2
        p.line([(cx, rail_y), (cx, cloud_y+cloud_h+9)], GREEN, 3.5)
        p.arrow(cx, cloud_y+cloud_h+5, GREEN, up=True)
        cardinality = "1 -> 0..1" if name == "profiles" else "1 -> 0..N"
        p.text(cx, 1326, "user_id [FK] -> auth.users.id", 14.3,
               GREEN, True, max_width=cw-15, align="center")
        p.text(cx, 1392, cardinality, 14, MUTED, align="center")
    p.text(52, 1393, "GERÇEK FK", 17, GREEN, True)
    p.rect(105, 1416, 4440, 74, ORANGE_PALE, radius=12)
    p.text(128, 1445, "MANTIKSAL BAĞ:", 17, ORANGE, True)
    p.text(319, 1445,
           "custom_foods.id  ->  food_log_entries.source_ref  (yalnız source='custom'; TEXT alan, SQL FK değil)",
           16.7, INK, max_width=4120)
    p.text(128, 1474,
           "Tarif/katalog kod verisidir; barkod araması kayıt açmaz. food_log_entries yalnız 'öğüne ekle' işleminde oluşur.",
           15.5, MUTED, max_width=4280)

    p.text(50, 1534, "CİHAZ | Drift / SQLite v2 + SharedPreferences", 27, BLUE, True)
    p.text(733, 1534, "Yerel tabloların tüm alanları; burada user_id ve tablolar arası SQL FK yok", 17, MUTED)
    local_y, local_h = 1570, 678
    p.rect(xs[0], local_y, cw, 280, WHITE, radius=15, stroke=EDGE)
    p.rect(xs[0], local_y, cw, 64, BLUE, radius=15)
    p.rect(xs[0], local_y+40, cw, 24, BLUE, radius=0)
    p.text(xs[0]+22, local_y+41, "SharedPreferences", 25, WHITE, True)
    for j, s in enumerate([
        "SQL tablosu değildir.",
        "Ad, profil, hedef, alerji ve rıza",
        "önce cihaz tercihlerinde tutulur.",
        "İzin varsa public.profiles kopyası",
        "buluta gönderilir.",
    ]):
        p.text(xs[0]+24, local_y+109+j*34, s, 17.1,
               INK if j == 0 else MUTED, bold=j == 0, max_width=cw-45)
    p.card(xs[1], local_y, cw, local_h, "sync_state", local["sync_state"],
           cloud=False, screens="Senkronizasyon imleci; kullanıcı verisi değil")
    p.rect(xs[1]+22, 1740, cw-44, 185, BLUE_PALE, radius=10)
    for j, s in enumerate([
        "Buluttan çekme durumunu tutar.",
        "Kullanıcı ekranına doğrudan", "içerik vermez; user_id veya FK yok.",
    ]):
        p.text(xs[1]+38, 1784+j*39, s, 17, MUTED, max_width=cw-72)
    for idx, name in [(2, "weight_entries"), (3, "water_logs"),
                      (4, "custom_foods"), (5, "food_log_entries")]:
        p.card(xs[idx], local_y, cw, local_h, name, local[name], cloud=False,
               screens="Yerel kayıt | izin + giriş olursa bulut kopyası")

    p.text(52, 2292,
           "SONUÇ: 08 İlerleme / 09 Profil ekranları profiles + weight_entries + water_logs + food_log_entries verilerini okur.",
           17.5, INK, True, max_width=4440)
    p.text(52, 2324,
           "PK = birincil anahtar   FK = yabancı anahtar   UK = benzersiz   ? = NULL olabilir   |   water_logs bulut: UNIQUE(user_id, date)",
           16.3, MUTED, max_width=4440)
    p.text(52, 2352,
           "Kaynak: supabase/migrations/20261007140000_initial_schema.sql + 20261008090000_profile_weight.sql; drift_schemas/app_database/drift_schema_v2.json",
           14.5, MUTED, max_width=4440)
    p.pdf.showPage()
    p.pdf.save()
    print(OUT)


if __name__ == "__main__":
    main()
