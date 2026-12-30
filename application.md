# Denge uygulaması

Denge, Türk mutfağına odaklanan bir kalori ve beslenme takip uygulamasıdır.
Kullanıcı yediklerini, içtiği suyu ve kilosunu kaydeder. Günlük kalori ve makro
hedeflerini takip eder, kilo değişimini görür ve tarifleri günlüğüne ekleyebilir.
Depo adı **EatWellApp**, Flutter paket adı `denge`, hedef platformlar Android ve iOS’tur.

Bu dosya ekibe ve projeye yeni katılan bir asistana başlangıç noktası sağlar.
Görünüm için mockuplara, uygulama davranışı için Dart koduna, tablo ve kısıtlar
için Drift şemasına ve Supabase migration dosyalarına bak.

## Kullanıcı akışları

| Akış | Kullanıcı ne yapar? | Kod |
| --- | --- | --- |
| Hesap ve başlangıç | E-posta ile kayıt olur, giriş yapar veya hesapsız devam eder. Kayıtta verilen alerjen yanıtları sağlık verisi onayında özetlenir ve düzenlenebilir. Onay verilince kaydedilir. Bulut yedekleme için ayrı onay alınır. | [Hesap ve onay ekranları](lib/screens/auth/) |
| Kişisel hedef | Yaş, boy, kilo, cinsiyet, aktivite ve kilo hedefiyle kişisel plan oluşturur. Kilo alma veya verme için hedef kilo ve haftalık tempo seçilir. Kilo korumada mevcut kilo hedef alınır. | [Kurulum ekranları](lib/screens/setup/) · [Hedef hesabı](lib/data/nutrition_targets.dart) |
| Ana sayfa ve günlük | Günün kalori ve makro özetini görür. Öğünlere yiyecek ekler, porsiyonu düzenler ve kayıt siler. Su kartından 250 ml’lik bardakları kaydeder ve günlük su hedefini değiştirir. Haftalık seri, günlüğe veri girilen günlerden hesaplanır. | [Ana sayfa](lib/screens/home/home_screen.dart) · [Su kartı](lib/screens/home/water_tracker_card.dart) · [Günlük](lib/screens/diary/diary_screen.dart) |
| Yiyecek bulma | Katalogda arar, barkod okutur, fotoğraftan aday seçer ya da kendi yiyeceğini kaydeder. Porsiyon ve öğün onaylanınca günlük kaydı oluşur. | [Arama](lib/screens/search/search_screen.dart) · [Yiyecek detayları](lib/screens/food/) |
| Tarifler ve ilerleme | Tarif bulur, favoriye alır, günlüğe ekler ve kilo geçmişini izler. Profil ekranında hedefleri ve ilerlemeyi görür. | [Tarifler](lib/screens/recipes/) · [İlerleme](lib/screens/progress/progress_screen.dart) · [Profil](lib/screens/profile/) |

### Son geliştirmeler

- **Çıkış ve hesap silme (B6)** — Çıkıştan önce bekleyen kayıtlar gönderilir; gönderilemezse uygulama uyarır ve "Yine de çık" seçeneği sunar. Kayıtlar telefonda hesaba bağlı kalır. Ayarlar'daki "Hesabımı sil" hesabı, bulut yedeğini ve telefondaki kopyayı siler; sunucu onaylamazsa telefonda hiçbir şey silinmez. "Bu cihazdaki verileri sil" yalnızca telefonu temizler.
- **Kayıtların buluttan geri gelmesi (B5)** — Aynı hesapla başka telefonda girip bulut onayı verince yemek, su, kilo ve özel yiyecekler geri gelir; ekleme, düzenleme ve silmeler eşitlenir. Aynı kayıt iki yerde değiştiyse son değişiklik kalır. Yarıda kesilen indirme sonraki turda devam eder. Eşitleme uygulama açılınca, öne gelince, yerel bir değişiklikten sonra ve "Şimdi eşitle" ile çalışır; açık duran telefona anlık bildirim gitmez.
- **Hesapların ayrılması** — Her hesap ve hesapsız kullanım kendi SQLite dosyasını, profil ayarlarını ve bulut onayını kullanır ([`account_preferences.dart`](lib/data/account_preferences.dart)). Hesap değişirken yolda olan kayıtlar atılır, diğer hesaba yazılmaz.
- **Malzemeden tarif önerisi** — `feature/malzemeden-tarif-onerisi` dalında, Tarifler sayfasındaki "Malzemelerimle tarif bul" kartı ve aramadaki sabit "Malzemelerimle tarif bul" düğmesi üç adımlı öneri ekranını açar: malzeme seçimi → öğün/süre/ekipman tercihleri → mevcut 51 tariften sonuçlar. Öğün ve arama metni taşınır. Tam eşleşmeler ve en fazla üç eksiği olan tarifler ayrılır; eksiklerin tamamı gösterilir. Tarif detayı, favoriler ve porsiyon/öğün onayı mevcut bileşenleri kullanır. Onaylanmadan günlük kaydı oluşmaz. Manuel yiyecek formu boş arama sonucundaki "Yiyeceği kendin ekle" ve tanınmayan barkod akışında kullanılmaya devam eder.
- **Liquid Glass arayüzü** — Ana sayfadaki cam yüzeyi Günlük, İlerleme, Tarifler, Profil, Ayarlar, yiyecek ekleme ve hesap/kurulum ekranlarına taşındı. Kartlar `LiquidGlassSurface`, ortak form alanları ve tema üzerinden aynı görünümü kullanıyor. Seçili seçenekler yeşil vurgulu, porsiyonun artı ve eksi kontrolleri aynı renkte. Cam kırılması iç içe kaydırma ve ekran geçişlerinin konumunu izliyor. Cihazın ve uygulamanın azaltılmış hareket ayarı birlikte uygulanıyor.
- **Cam pencereler ve seçiciler** — `LiquidGlassDialog` ve `showLiquidGlassBottomSheet` ortak pencere/panel yapısını sağlıyor. Silme, çıkış ve e-posta doğrulama pencereleri ile öğün seçimi, fotoğraf eşleşmeleri ve KVKK metni bu yapıyı kullanıyor. Günlükteki takvim Türkçe yerelleştirilmiş. Bildirim saati iki kaydırmalı sütunla seçiliyor. `MeasurementRulerPicker` numaralı, ortası sabit oklu ölçüm cetvelidir. Kilo panelinde 0,1 kg, boy kurulumunda 1 cm adımları kullanılır. Kilo değeri elle de girilebilir. Değişiklikler Kaydet/Tamam/Devam onayına kadar ilgili panel veya kurulum ekranında kalır.
- **Son doğrulama** — 30 Aralık 2026'da `flutter analyze --no-pub lib test` temiz, 440 test geçti. Buluttan geri çekme ve hesap silme sahte bulutla test edildi, canlı Supabase ile denenmedi.
- **Tarif önerisi doğrulaması** — Tarif önerisi dalında `flutter analyze --no-pub` temiz, `flutter test --no-pub --concurrency=2` ile 351 test geçti. Yeni testler katalog kapsamını, malzeme eksiklerini, ekipman alternatiflerini, profil alerjenlerini, porsiyon onayını, geri dönüşleri ve favorileri doğrular. Dar ekranda açık/koyu tema, büyük yazı ve klavye açıkken malzeme seçimi test edildi. 12 Aralık 2026'da x64 debug APK derlendi. Emülatörde eksik/tam eşleşme, filtrelerin korunması, tarif detayı ve 1,5 porsiyon için 420 kcal hesabı doğrulandı. Son günlük onayı verilmedi; mevcut veritabanı kayıtları karşılaştırıldığında değişiklik bulunmadı. APK kurulumunda yetersiz depolama hatası alındığı için yeni derlenmiş Dart kernel dosyası mevcut uyumlu debug çalıştırıcısına yüklendi. APK'nın güncelleme kurulumu ve fiziksel cihaz testi bekliyor. Ayrıntılar [emülatör deneme notlarında](docs/TARIF_ONERILERI.md#emülatör-denemesi-12-aralık-2026).
- **Seçenekler ve kayıt yerleşimi** — `LiquidGlassChipSurface`, hedef ve alerjen seçeneklerinde Material zemini ile cam yüzeyin iki kez çizilmesini önler. Günlükteki gün kartlarında üst üste binen gölgeler kaldırıldı. Kayıt sayfası başlık ve alt bağlantılar dahil tek parça kayar; küçük ekranda büyük yazı ve klavye açıkken erişim test edildi.
- **Tasarım karşılaştırması** — [9 sayfalık PDF](output/pdf/Denge_Eski_Yeni_Tasarim_Karsilastirmasi.pdf), eski ve yeni koddan aynı örnek verilerle alınmış 17 karşılaştırma içerir. Son sayfada doğrudan emülatörden alınan güncel kilo ve takvim görüntüleri de bulunur. Görüntülerin kaynağı ve yeniden üretim adımları [karşılaştırma notlarında](output/design-comparison/README.md) yer alır.
- **Kayıt ve alerjenler** — Alerjen seçimi kayıt formuna eklendi. Yanıtlar sağlık onayına aktarılıyor ve orada düzenlenebiliyor.
- **Kilo hedefi ve plan** — Alma, verme ve koruma seçenekleri ile hedef kilo ve haftalık tempo alanları uyumlu hale getirildi. Kurulum ve profil ekranları aynı hedef kurallarını izliyor.
- **Ana sayfa ve sekmeler** — Özet ve seri gerçek günlük kayıtlarını kullanıyor. Günlük, İlerleme ve Profil kısayolları ilgili sekmeleri açıyor. Dar ekranlarda bazı kartların yerleşimi iyileştirildi.
- **Barkod** — Kamera ilk açılışta bir kez başlatılıyor. Sonuç kartı ürünün porsiyon etiketini gösteriyor ve seçilen öğünü detay ekranına taşıyor.
- **Proje belgeleri** — Boş kapaklı 16 sayfalık A4 raporda mockuplar ilgili tablo ve alanlarla birlikte gösteriliyor. Cihaz ve bulut şemaları için ER diyagramları hazır.

## Veri ve kod yapısı

[`main.dart`](lib/main.dart) uygulamayı ve yerel veritabanını başlatır.
[`router.dart`](lib/router.dart) ekran geçişlerini tanımlar.
Ekranlar `provider` üzerinden [`AppState`](lib/data/app_state.dart) ile çalışır.
Kayıt yolu **Ekran → AppState → Repository → DAO → Drift/SQLite** şeklindedir.
Bulut işlemleri senkron katmanından Supabase’e ulaşır.

| Katman | Saklanan veri veya davranış | Kaynak |
| --- | --- | --- |
| Drift / SQLite | Yemek günlüğü (`food_log_entries`), su (`water_logs`), kilo (`weight_entries`), özel yiyecekler (`custom_foods`) ve buluttan nereye kadar çekildiğini tutan `sync_state`. | [Tablo tanımları](lib/data/db/tables.dart) · [Şema sürümleri](drift_schemas/app_database/) |
| SharedPreferences | Yerel profil, hedefler, alerjen yanıtları, onay kayıtları, favoriler ve cihaz tercihleri. Günlük su hedefi de burada mililitre olarak saklanır. | [AppState](lib/data/app_state.dart) |
| Supabase | Hesap kimliği, izin verilirse `profiles` ve dört kullanıcı tablosunun bulut kopyası. Satır erişimi RLS politikaları ile kullanıcıya göre sınırlandırılır. | [Migration dosyaları](supabase/migrations/) · [RLS testleri](supabase/tests/rls_test.sql) |
| Uygulama varlıkları | Yerleşik yiyecek kataloğu ve tarifler. Günlük toplamları, seri ve rozetler kayıtlar üzerinden hesaplanır. | [Yiyecek kataloğu](lib/data/mock_data.dart) · [Tarifler](lib/data/recipes.dart) · [Hesaplamalar](lib/data/stats/) |

Günlük girdisi, ürünün adını, porsiyon etiketini ve besin değerlerini kayıt
anında kendi satırına kopyalar. Katalog değişse bile geçmiş kayıtlar kendi
değerlerini korur. Takvim günü cihazın yerel saatine göre `yyyy-MM-dd` olarak
saklanır. İşlem zamanları UTC milisaniyedir. Su için günde tek satır vardır.
Kilo için aynı güne birden fazla ölçüm girilebilir ve grafik son ölçümü kullanır.
Tekil kayıtların silinmesi `deleted_at` alanıyla işaretlenir.

### Barkod sorgusu

[Barkod ekranı](lib/screens/diary/barcode_screen.dart), `mobile_scanner` ile
okunan değeri önce kullanıcının özel yiyeceklerinde, ardından yerleşik örnek
katalogda arar. Eşleşme yoksa [ürün sorgusu](lib/data/product_lookup.dart)
Open Food Facts’in `/api/v2/product/{barkod}.json` adresinden ürün bilgisi ister.
Bu ağ sorgusu doğrudan uygulamadan yapılır ve API anahtarı gerektirmez.
Gelen ürün için porsiyon tabanı `100 g` olarak ayarlanır. Özel yiyecekler ve
yerleşik örnekler kendi porsiyon etiketini kullanır. Ürün bulunamazsa kullanıcı
etiket bilgilerini elle girebilir ve ürünü barkoduyla kaydedebilir.

## Durum ve kalan işler

| Durum | İş | Doğrulama |
| --- | --- | --- |
| Kod ve test hazır | Yerel kayıt akışı, düzenlenebilir su hedefi, barkod sonucu ve öğün onayından sonra kayıt, bulut izni ve buluta gönderme. Buluttan profil bilgisi alınabiliyor. | Su hedefi değişikliğinden sonra Flutter analizi temizdi ve 284 test geçti. Android emülatörü sanal kameradan demo barkodunu okuyup yerleşik ürünü buldu. |
| Cihazda denenecek | İnternete bağlı gerçek telefonda yerel katalogda olmayan bir paketli ürünü okutmak ve Open Food Facts’ten gelen sonucu günlüğe eklemek. | [Ayran demo barkodu](output/test/Denge_Barkod_Demo.png) yerleşik kataloğa gider. Canlı servis denemesi için başka bir ürün kullanılır. |
| B5 — Kod ve test hazır | Aynı hesapla başka cihazda yemek, su, kilo ve özel yiyecek kayıtlarını buluttan geri çekmek. | İki sanal cihaz ve sahte bulutla test edildi. İki gerçek telefon ve canlı Supabase ile ekleme, düzenleme ve silme denenecek. |
| B6 — Kod ve test hazır | Oturum kapatma sırasında gönderilmemiş kayıtları ele almak ve hesap silmeyi uygulamada tamamlamak. | Sahte bulutla test edildi. Canlı Supabase'te yalnızca bu iş için açılmış bir deneme hesabıyla denenecek. |

B5 ve B6’nın kabul koşulları [geliştirme planında](CLAUDE.md) yer alır. Hesap
silindiğinde başka telefonlardaki yerel kopya o telefonda kalır. Çekme imleci için sunucunun `server_updated_at`
alanı kullanılır. Çakışmalarda kayıt sürümü `updated_at`
üzerinden karşılaştırılır. [Senkron motoru](lib/data/sync/sync_engine.dart) ·
[Senkron DAO](lib/data/db/daos/sync_dao.dart) · [Senkron testleri](test/data/sync/)

Sağlık rızası metninin depodaki sürümü taslaktır. Metnin güncel sürümünü
[rıza tanımından](lib/data/health_consent.dart) kontrol et.

## Yerelde çalıştırma

```bash
flutter pub get
flutter run
```

Bu komutlarla yerel kullanım denenebilir. Hesap ve bulut akışlarını test etmek
için [`env/example.json`](env/example.json) dosyasını `env/dev.json` olarak
kopyala ve yetkili geliştirme projesinin `SUPABASE_URL` ve
`SUPABASE_PUBLISHABLE_KEY` değerlerini gir. `env/dev.json` Git dışında tutulur.

```bash
flutter run --dart-define-from-file=env/dev.json
flutter analyze --no-pub
flutter test --no-pub
```

Kamera testi için Android veya iOS telefon kullan. Flutter testlerinde ağ ve
Supabase işlemleri için [test yardımcılarını](test/helpers/) kullan. Drift
şemasında değişiklik gerekiyorsa yeni bir migration ile ilerle ve geçişi test et.
Arayüz değişikliklerini açık ve koyu temada, büyük yazı boyutuyla da kontrol et.
Commit başlıkları kısa ve Türkçe olsun. Yapılan işi `eklendi`, `düzeltildi` veya
`giderildi` gibi tamamlanmış bir fiille anlat.

## Proje kaynakları

- [README](README.md) — Kullanıcı özellikleri ve genel kurulum
- [Geliştirme planı ve kuralları](CLAUDE.md) — Mimari, test, migration ve senkron ayrıntıları
- [ER diyagramı ve veri sözlüğü](docs/ER_DIYAGRAMI.md) — Gerçek tablo ilişkileri ve alanlar
- [Mockup ve veri eşlemesi](docs/MOCKUP_VERI_ESLESMESI.md) — Hangi ekranın hangi veriyi kullandığı
- [A4 proje raporu](output/pdf/Denge_Proje_Raporu_A4.pdf) — Ekip veya danışmanla paylaşılacak görsel rapor
