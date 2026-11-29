# Denge uygulaması

Denge, Türk mutfağına odaklanan bir kalori ve beslenme takip uygulamasıdır.
Kullanıcı yediklerini, içtiği suyu ve kilosunu kaydeder. Günlük kalori ve makro
hedeflerini takip eder, kilo değişimini görür ve tarifleri günlüğüne ekleyebilir.
Depo adı **EatWellApp**, Flutter paket adı `denge`, hedef platformlar Android ve iOS’tur.

Bu dosya ekibe ve projeye yeni katılan bir asistana başlangıç noktası sağlar.
Görünüm için mockuplara, uygulama davranışı için Dart koduna, tablo ve kısıtlar
için Drift şemasına ve Supabase migration dosyalarına bak. Bu dosyadaki durum
özeti `39c2d22` commit’i üzerinden hazırlanmıştır.

## Kullanıcı akışları

| Akış | Kullanıcı ne yapar? | Kod |
| --- | --- | --- |
| Hesap ve başlangıç | E-posta ile kayıt olur, giriş yapar veya hesapsız devam eder. Kayıtta verilen alerjen yanıtları sağlık verisi onayında özetlenir ve düzenlenebilir. Onay verilince kaydedilir. Bulut yedekleme için ayrı onay alınır. | [Hesap ve onay ekranları](lib/screens/auth/) |
| Kişisel hedef | Yaş, boy, kilo, cinsiyet, aktivite ve kilo hedefiyle kişisel plan oluşturur. Kilo alma veya verme için hedef kilo ve haftalık tempo seçilir. Kilo korumada mevcut kilo hedef alınır. | [Kurulum ekranları](lib/screens/setup/) · [Hedef hesabı](lib/data/nutrition_targets.dart) |
| Ana sayfa ve günlük | Günün kalori ve makro özetini görür. Öğünlere yiyecek ekler, porsiyonu düzenler, kayıt siler ve su tüketimini bardak olarak kaydeder. Haftalık seri, günlüğe veri girilen günlerden hesaplanır. | [Ana sayfa](lib/screens/home/home_screen.dart) · [Günlük](lib/screens/diary/diary_screen.dart) |
| Yiyecek bulma | Katalogda arar, barkod okutur, fotoğraftan aday seçer ya da kendi yiyeceğini kaydeder. Porsiyon ve öğün onaylanınca günlük kaydı oluşur. | [Arama](lib/screens/search/search_screen.dart) · [Yiyecek detayları](lib/screens/food/) |
| Tarifler ve ilerleme | Tarif bulur, favoriye alır, günlüğe ekler ve kilo geçmişini izler. Profil ekranında hedefleri ve ilerlemeyi görür. | [Tarifler](lib/screens/recipes/) · [İlerleme](lib/screens/progress/progress_screen.dart) · [Profil](lib/screens/profile/) |

### Son geliştirmeler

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
| Drift / SQLite | Yemek günlüğü (`food_log_entries`), su (`water_logs`), kilo (`weight_entries`), özel yiyecekler (`custom_foods`) ve senkron için ayrılmış `sync_state` tablosu. | [Tablo tanımları](lib/data/db/tables.dart) · [Şema sürümleri](drift_schemas/app_database/) |
| SharedPreferences | Yerel profil, hedefler, alerjen yanıtları, onay kayıtları, favoriler ve cihaz tercihleri. | [AppState](lib/data/app_state.dart) |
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
| Kod ve test hazır | Yerel kayıt akışı, barkod sonucu ve öğün onayından sonra kayıt, bulut izni ve buluta gönderme. Buluttan profil bilgisi alınabiliyor. | `39c2d22` push’u öncesinde Flutter analizi temizdi ve 282 test geçti. Android emülatöründe barkod ekranının kamera izni ve canlı önizlemesi gözlemlendi. |
| Cihazda denenecek | İnternete bağlı gerçek telefonda yerel katalogda olmayan bir paketli ürünü okutmak ve Open Food Facts’ten gelen sonucu günlüğe eklemek. | [Ayran demo barkodu](output/test/Denge_Barkod_Demo.png) yerleşik kataloğa gider. Canlı servis denemesi için başka bir ürün kullanılır. |
| B5 — Açık | Aynı hesapla başka cihazda yemek, su, kilo ve özel yiyecek kayıtlarını buluttan geri çekmek. | Önce yemek günlüğüyle başlanabilir. İki cihazda ekleme, düzenleme ve silme eşleşmeli. Daha eski bulut kaydı yeni yerel değişikliği ezmemeli. |
| B6 — Açık | Oturum kapatma sırasında gönderilmemiş kayıtları ele almak ve hesap silmeyi uygulamada tamamlamak. | SQL’de `delete_my_account()` var. Uygulama akışında sunucudaki silme sonucu ile yerel temizliğin sırası ve hata senaryoları doğrulanmalı. |

B5 ve B6’nın ayrıntılı kabul koşulları [geliştirme planında](CLAUDE.md) yer alır.
Senkron çalışmasına mevcut `push()` akışından, senkron veri erişiminden ve
sahte bulut servisli testlerden başla. B5’te çekme imleci için sunucunun
`server_updated_at` alanı kullanılır. Çakışmalarda kayıt sürümü `updated_at`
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
