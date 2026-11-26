"""Draw the account-to-results journey as a staggered, full-column cloud ER poster."""

from __future__ import annotations

from math import atan2, cos, sin
from pathlib import Path

from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from generate_full_er_diagrams import cloud_columns


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "output" / "pdf" / "Denge_Kayit_Giris_Sonrasi_Zikzak_ER.pdf"
W, H = 6050, 2450

FONT_DIR = Path("C:/Windows/Fonts")
pdfmetrics.registerFont(TTFont("Segoe", str(FONT_DIR / "segoeui.ttf")))
pdfmetrics.registerFont(TTFont("Segoe-Bold", str(FONT_DIR / "segoeuib.ttf")))

BG = HexColor("#F5F8F4")
WHITE = HexColor("#FFFFFF")
DARK = HexColor("#15271D")
MUTED = HexColor("#50675A")
GREEN = HexColor("#187747")
GREEN_PALE = HexColor("#E4F3E9")
BLUE = HexColor("#266EA5")
BLUE_PALE = HexColor("#E7F1FA")
ORANGE = HexColor("#AD642A")
ORANGE_PALE = HexColor("#FFF1E4")
BORDER = HexColor("#C6DBCC")


def box(c: canvas.Canvas, x: float, top: float, w: float, h: float,
        fill, radius=16, stroke=None) -> None:
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.setLineWidth(2)
    c.roundRect(x, H-top-h, w, h, radius, stroke=bool(stroke), fill=1)


def text(c: canvas.Canvas, x: float, top: float, value: str,
         size: float, color=DARK, bold=False, max_width=None,
         align="left") -> None:
    name = "Segoe-Bold" if bold else "Segoe"
    if max_width is not None:
        while pdfmetrics.stringWidth(value, name, size) > max_width and size > 12:
            size -= .25
    c.setFillColor(color)
    c.setFont(name, size)
    if align == "center":
        c.drawCentredString(x, H-top, value)
    elif align == "right":
        c.drawRightString(x, H-top, value)
    else:
        c.drawString(x, H-top, value)


def stroke(c: canvas.Canvas, points: list[tuple[float, float]], color,
           width=5, dash=None) -> None:
    c.saveState()
    c.setStrokeColor(color)
    c.setLineWidth(width)
    c.setLineCap(1)
    c.setLineJoin(1)
    if dash:
        c.setDash(dash)
    p = c.beginPath()
    p.moveTo(points[0][0], H-points[0][1])
    for x, y in points[1:]:
        p.lineTo(x, H-y)
    c.drawPath(p)
    c.restoreState()


def arrow_head(c: canvas.Canvas, x: float, top: float, color,
               angle=0.0, size=23) -> None:
    # Angle is in top-left page coordinates, zero pointing to the right.
    ux, uy = cos(angle), sin(angle)
    vx, vy = -uy, ux
    points = [
        (x, top),
        (x-size*ux+size*.62*vx, top-size*uy+size*.62*vy),
        (x-size*ux-size*.62*vx, top-size*uy-size*.62*vy),
    ]
    p = c.beginPath()
    p.moveTo(points[0][0], H-points[0][1])
    for px, py in points[1:]:
        p.lineTo(px, H-py)
    p.close()
    c.setFillColor(color)
    c.drawPath(p, fill=1, stroke=0)


def curve_arrow(c: canvas.Canvas, sx: float, sy: float, tx: float, ty: float,
                color=BLUE, width=9, dash=None, label=None) -> None:
    c.saveState()
    c.setStrokeColor(color)
    c.setLineWidth(width)
    c.setLineCap(1)
    if dash:
        c.setDash(dash)
    p = c.beginPath()
    p.moveTo(sx, H-sy)
    span = tx-sx
    p.curveTo(sx+span*.47, H-sy, tx-span*.47, H-ty, tx-25, H-ty)
    c.drawPath(p)
    c.restoreState()
    arrow_head(c, tx, ty, color, size=27 if color == BLUE else 20)
    if label:
        mid_x, mid_y = (sx+tx)/2, (sy+ty)/2
        box(c, mid_x-54, mid_y-65, 108, 39, WHITE, radius=9)
        text(c, mid_x, mid_y-39, label, 16, color, True, align="center")


def table(c: canvas.Canvas, x: float, top: float, title: str, stage: int,
          columns: list[tuple[str, str, str]], screens: str,
          action: str, *, auth=False) -> None:
    w, h = 760, 1040
    box(c, x, top, w, h, WHITE, stroke=BORDER)
    box(c, x, top, w, 78, GREEN, radius=16)
    box(c, x, top+50, w, 28, GREEN, radius=0)
    text(c, x+29, top+50, title, 31, WHITE, True, max_width=610)
    box(c, x+w-93, top+18, 65, 44, WHITE, radius=10)
    text(c, x+w-60, top+47, str(stage), 23, GREEN, True, align="center")
    text(c, x+29, top+112, action, 17.5, GREEN, True, max_width=680)
    text(c, x+29, top+141, screens, 14.2, MUTED, max_width=680)
    row_top, gap = top+182, 34
    for i, (name, kind, key) in enumerate(columns):
        y = row_top+i*gap
        fill = GREEN_PALE if key else BG if i%2 == 0 else WHITE
        box(c, x+17, y-23, w-34, 32, fill, radius=3)
        if key:
            text(c, x+26, y, f"[{key}]", 13.3, GREEN, True)
        text(c, x+115, y, name, 18.1, DARK, bool(key), max_width=380)
        text(c, x+w-25, y, kind, 16.6, MUTED, max_width=215, align="right")

    if auth:
        box(c, x+25, top+348, w-50, 360, BLUE_PALE, radius=13)
        lines = [
            "Supabase Auth tarafından yönetilir.",
            "Kayıt: yeni kullanıcı kimliği oluşur.",
            "Giriş: mevcut hesap doğrulanır.",
            "Şifre özeti Auth içindedir.",
            "Bu repo Auth'un tam şemasını tanımlamaz;",
            "yalnız ilgili dört alan gösterilir.",
        ]
        for i, line in enumerate(lines):
            text(c, x+47, top+410+i*48, line, 19.5,
                 BLUE if i == 0 else MUTED, i == 0, max_width=w-92)
    elif len(columns) < 10:
        box(c, x+25, top+590, w-50, 200, BG, radius=12)
        text(c, x+47, top+638, "Bu adımın verisi sonraki ekranda da okunabilir.",
             17, MUTED, max_width=w-92)
        text(c, x+47, top+684, "Kayıt sahibi user_id ile auth.users.id'ye bağlıdır.",
             17, MUTED, max_width=w-92)

    c.setStrokeColor(BORDER)
    c.line(x+25, H-(top+934), x+w-25, H-(top+934))
    text(c, x+28, top+968,
         "PK/FK: user_id -> auth.users.id" if title == "public.profiles" else
         "FK: user_id -> auth.users.id" if not auth else
         "Kullanıcı kimliği: auth.users.id [PK]",
         17.2, GREEN, True, max_width=w-55)
    text(c, x+28, top+1003,
         "1 kullanıcı -> 0..1 profil" if title == "public.profiles" else
         "1 kullanıcı -> 0..N satır" if not auth else
         "Beş public tablo bu kimliğe bağlanır.",
         16, MUTED, max_width=w-55)


def main() -> None:
    cloud = cloud_columns()
    assert {name: len(rows) for name, rows in cloud.items()} == {
        "profiles": 22, "food_log_entries": 19, "water_logs": 8,
        "weight_entries": 9, "custom_foods": 15,
    }
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    c = canvas.Canvas(str(OUTPUT), pagesize=(W, H), pageCompression=1)
    c.setTitle("Denge - Kayıt/Giriş Sonrası Zikzak ER ve Veri Yolu")
    box(c, 0, 0, W, H, BG, radius=0)
    text(c, 80, 82, "Denge | Kayıt veya girişten sonra kullanıcı verisinin yolu", 48, DARK, True)
    text(c, 80, 130,
         "Mavi ok = örnek ekran/işlem yolu (FK değil)   |   Yeşil çizgi = gerçek SQL yabancı anahtarı   |   Turuncu = FK olmayan kod eşleşmesi",
         22, MUTED)

    xs = [80, 960, 1840, 2720, 3600, 4480]
    ys = [450, 210, 600, 270, 650, 360]
    titles = ["auth.users*", "public.profiles", "public.weight_entries",
              "public.water_logs", "public.custom_foods", "public.food_log_entries"]
    fields = [
        [("id", "UUID", "PK"), ("email", "VARCHAR(255)?", ""),
         ("encrypted_password", "VARCHAR(255)?", "HASH"),
         ("created_at", "TIMESTAMPTZ?", "")],
        cloud["profiles"], cloud["weight_entries"], cloud["water_logs"],
        cloud["custom_foods"], cloud["food_log_entries"],
    ]
    screens = [
        "02 Kayıt / giriş", "02 Kayıt-alerjen; 03 Hedef; 09 Profil",
        "03 İlk kilo; 08 İlerleme", "04 Ana sayfa-su; 08 İlerleme",
        "06 Özel yiyecek; 10 Arama; 11 Barkod", "05 Günlük; 07 Tarif; 12 Öğün; 08 İlerleme",
    ]
    actions = ["HESAP / KİMLİK", "PROFİL / HEDEF / RIZA (İZİNLİ BULUT KOPYASI)", "İLK VE SONRAKİ KİLO",
               "GÜNLÜK SU", "İSTEĞE BAĞLI ÖZEL ÜRÜN", "PORSİYON / ÖĞÜN KAYDI"]

    # Entry points converge on the same Supabase Auth user.
    box(c, 80, 224, 320, 88, BLUE_PALE, radius=13)
    text(c, 240, 261, "YENİ KAYIT", 20, BLUE, True, align="center")
    text(c, 240, 292, "Hesap oluşturur", 15, MUTED, align="center")
    box(c, 430, 224, 320, 88, BLUE_PALE, radius=13)
    text(c, 590, 261, "MEVCUT GİRİŞ", 20, BLUE, True, align="center")
    text(c, 590, 292, "Hesabı doğrular", 15, MUTED, align="center")
    stroke(c, [(240, 312), (240, 365), (460, 365), (460, 431)], BLUE, 5)
    stroke(c, [(590, 312), (590, 365), (460, 365)], BLUE, 5)
    arrow_head(c, 460, 449, BLUE, angle=1.5708, size=21)

    for i in range(6):
        table(c, xs[i], ys[i], titles[i], i+1, fields[i], screens[i], actions[i],
              auth=i == 0)

    # A wave-like reading path, deliberately not a straight row of tables.
    for i in range(5):
        curve_arrow(c, xs[i]+760, ys[i]+520, xs[i+1], ys[i+1]+520,
                    label="SONRA")

    # The only SQL relationships among these cards: five user_id foreign keys.
    rail_y = 1854
    centers = [x+380 for x in xs]
    stroke(c, [(centers[0], ys[0]+1040), (centers[0], rail_y),
               (centers[-1], rail_y)], GREEN, 5)
    text(c, centers[0], 1815, "auth.users.id [PK]", 18, GREEN, True, align="center")
    for i in range(1, 6):
        bottom = ys[i]+1040
        stroke(c, [(centers[i], rail_y), (centers[i], bottom+19)], GREEN, 4.2)
        arrow_head(c, centers[i], bottom+2, GREEN, angle=-1.5708, size=20)
        field = "profiles.user_id [PK/FK]" if i == 1 else f"{titles[i].split('.')[-1]}.user_id [FK]"
        text(c, centers[i], 1905, field, 17, GREEN, True,
             max_width=805, align="center")

    # A conditional code-level connection, intentionally not drawn as an FK.
    curve_arrow(c, xs[4]+760, ys[4]+790, xs[5], ys[5]+960,
                color=ORANGE, width=5, dash=[13, 9])

    # Last screen consumes prior records but does not create another SQL table.
    box(c, 5360, 690, 600, 550, BLUE_PALE, radius=17, stroke=BLUE)
    text(c, 5390, 751, "İLERLEME / PROFİL", 28, BLUE, True)
    text(c, 5390, 801, "Yeni tablo oluşturmaz; okur:", 19, DARK)
    for i, line in enumerate([
        "profiles: hedef ve kişisel bilgi",
        "weight_entries: kilo grafiği",
        "water_logs: su ilerlemesi",
        "food_log_entries: günlük / seri",
    ]):
        text(c, 5390, 853+i*53, line, 18.5, MUTED, max_width=530)
    text(c, 5390, 1156, "Özetler kayıtlardan hesaplanır.", 17, BLUE, True)
    curve_arrow(c, xs[5]+760, ys[5]+520, 5360, 965, label="OKU")

    box(c, 80, 1990, 5880, 332, WHITE, radius=18, stroke=BORDER)
    box(c, 105, 2018, 2800, 114, GREEN_PALE, radius=12)
    text(c, 130, 2058, "GERÇEK SQL BAĞI", 20, GREEN, True)
    text(c, 130, 2096,
         "profiles.user_id (PK/FK) ve diğer dört tablonun user_id (FK) -> auth.users.id; ON DELETE CASCADE.",
         18.6, DARK, max_width=2730)
    box(c, 2930, 2018, 3005, 114, ORANGE_PALE, radius=12)
    text(c, 2955, 2058, "MANTIKSAL BAĞ (FK DEĞİL)", 20, ORANGE, True)
    text(c, 2955, 2096,
         "source='custom' ise food_log_entries.source_ref (TEXT) = custom_foods.id metni.",
         18.6, DARK, max_width=2930)
    text(c, 115, 2190,
         "Bu poster bulut PostgreSQL ER şemasını gösterir: public tablolarının bütün alanları vardır; auth.users* yalnız repo ile ilgili seçili alanlardır.",
         18, MUTED, max_width=5750)
    text(c, 115, 2230,
         "Cihazda profil SharedPreferences; günlük/su/kilo/özel yiyecek Drift SQLite. Bulut kopyaları giriş ve izinle oluşur; yerelde SQL FK yoktur.",
         18, MUTED, max_width=5750)
    text(c, 115, 2270,
         "Tarih alanları mevcut bulut şemasında TEXT'tir; water_logs için UNIQUE(user_id, date). Özel yiyecek zorunlu değildir: katalog/tarif doğrudan günlüğe eklenebilir.",
         18, MUTED, max_width=5750)
    text(c, 82, 2400,
         "Kaynak: supabase/migrations/20261007140000_initial_schema.sql + 20261008090000_profile_weight.sql",
         16, MUTED)
    c.showPage()
    c.save()
    print(OUTPUT)


if __name__ == "__main__":
    main()
