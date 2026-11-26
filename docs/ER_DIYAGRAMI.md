# Denge — güncel ER diyagramı ve veri sözlüğü

Bu belge, **14 Ekim 2026'da depoda bulunan şemayı** açıklar. Kaynaklar
[`lib/data/db/tables.dart`](../lib/data/db/tables.dart),
[`drift_schema_v2.json`](../drift_schemas/app_database/drift_schema_v2.json) ve
[`supabase/migrations/`](../supabase/migrations/) dosyalarıdır. Canlı Supabase
projesindeki migration uygulama durumu bu belge hazırlanırken sorgulanmadı.

## Diyagramlar

| Çıktı | Kullanım |
| --- | --- |
| [Kayıt/giriş sonrası zikzak ER ve veri yolu](../output/pdf/Denge_Kayit_Giris_Sonrasi_Zikzak_ER.pdf) / [PNG önizleme](er/denge_kayit_giris_zikzak_er.png) | Aynı doğrultuda olmayan tam bulut tablo kutuları; kayıt ve giriş dalları, mavi örnek işlem yolu, beş yeşil gerçek FK ve turuncu mantıksal özel yiyecek bağlantısı |
| [Mockup yanında tam tablo ve bağlantı rehberi](../output/pdf/Denge_Mockup_Tablo_ve_Baglanti_Rehberi.pdf) | 12 sayfa: her mockup, kullandığı tabloların tüm sütunları ve türleri, vurgulu alanlar, altında gerçek FK ve sonraki kullanım açıklaması |
| [Tek sayfada kullanıcı akışı ve tam ER posteri](../output/pdf/Denge_Tek_Sayfa_Kullanici_Akisi_ER.pdf) | Tablo kutularının sağ/sol orta kenarları arasındaki büyük mavi oklarla soldan sağa işlem sırası; bütün uygulama SQL sütunları ve türleri, ayrı gösterilen gerçek FK'ler, kod eşleşmesi ve yerel saklama; geniş yatay vektör PDF |
| [İlk girişten ekranlara veri akışı, altı sayfalık PDF](er/Denge_Ekrandan_Tabloya_Kullanici_Akisi.pdf) | 1: soldan sağa 12 mockup ve tüm bulut tablo sütunları; 2–3: her ekranın okuduğu/yazdığı tablo ve alanlar; 4: yakın plan tam bulut ER; 5: tam yerel SQLite tabloları; 6: ekran → saklama → sonraki ekran veri izi |
| [Ekran akışı, SVG](er/denge_ekrandan_tabloya_akis.svg) / [ekran–tablo matrisi 01–06, SVG](er/denge_ekrandan_tabloya_akis_matris_1.svg) / [ekran–tablo matrisi 07–12, SVG](er/denge_ekrandan_tabloya_akis_matris_2.svg) / [yerel tam tablolar, SVG](er/denge_ekrandan_tabloya_akis_yerel_tablolar.svg) / [veri izi, SVG](er/denge_ekrandan_tabloya_akis_veri_izi.svg) | Yakınlaştırılabilir sunum görselleri |
| [Alan düzeyinde bağlantılar, iki sayfalık PDF](er/Denge_Alan_Duzeyinde_Tablo_Baglantilari.pdf) | Ekip görseline benzer kutulu görünüm: ilk sayfada `auth.users.id` → beş `user_id` gerçek FK'si; ikinci sayfada FK olmayan kod/depolama eşleşmeleri |
| [Gerçek FK bağlantıları, SVG](er/denge_alan_baglantilari.svg) / [mantıksal eşleşmeler, SVG](er/denge_alan_baglantilari_mantiksal.svg) | Yakınlaştırılabilir ve düzenlenebilir iki görsel |
| [Tam alanlı üç sayfalık PDF](er/Denge_ER_Tam_Alanlar.pdf) | Hocaya gösterilecek sürüm; bütün uygulama sütunları, gerçek FK bağlantıları ve uygulama veri akışı |
| [Tam bulut ER diyagramı, SVG](er/denge_bulut_er_tam.svg) | Ölçeklenebilir tam alanlı görsel |
| [Tam yerel veri modeli, SVG](er/denge_yerel_veri_modeli_tam.svg) | Yerel beş tablonun bütün sütunları |
| [Tablo bağlantıları ve veri akışı, SVG](er/denge_iliskiler_ve_veri_akisi.svg) | Hangi alan nereye bağlı, çokluk ve FK olmayan veri kopyaları |
| [Tam bulut Mermaid kaynağı](er/denge_bulut_er_tam.mmd) | Düzenlenebilir tam alanlı kaynak |
| [Tam yerel Mermaid kaynağı](er/denge_yerel_veri_modeli_tam.mmd) | Düzenlenebilir tam alanlı kaynak |
| [Özet bulut diyagramı](er/denge_bulut_er.svg) / [özet yerel model](er/denge_yerel_veri_modeli.svg) | Küçük ekranda okunacak seçilmiş alanlar |
| [Özet iki sayfalık PDF](er/Denge_ER_Diyagrami.pdf) | Hızlı genel bakış; tam sütun listesi değildir |
| [12 ekran ve ER eşleştirmesi, PDF](../mockups/Denge_12_Ekran_ER_Eslesmesi.pdf) | Hocaya gösterilecek sürüm; her ekranın yanında ilgili tablo, alan ve FK |
| [Önceki ekran ve tablo eşleştirme sunumu](../mockup/Denge_ER_eslesmeli_mockup.pdf) | Eski dokuz sayfalık sunum; yeni 12 ekranın tamamını kapsamaz |

**Sunum kuralı:** Tam alanlı PDF uygulamanın migration ve Drift şemasındaki
bütün tablo sütunlarını gösterir. `auth.users` Supabase tarafından yönetildiği
için yalnız ilişkiyi ve e-posta/şifreli girişi açıklayan seçilmiş alanları
gösterilir; Supabase Auth'un tüm iç şeması çizilmez. Alttaki küçük görseller
özettir. CHECK kısıtları, RLS politikaları, indeksler ve trigger'lar ER
kutularında değil, migration SQL'inde ve aşağıdaki veri sözlüğünde açıklanır.

![Supabase ER diyagramı](er/denge_bulut_er.svg)

## Kapsam ve okuma kuralı

Bulut ER diyagramındaki **beş çizginin tamamı gerçek yabancı anahtardır**:
`public.profiles.user_id`, `food_log_entries.user_id`, `water_logs.user_id`,
`weight_entries.user_id` ve `custom_foods.user_id`, `auth.users.id` alanına
`ON DELETE CASCADE` ile bağlıdır. `auth.users` Supabase Auth tarafından yönetilir;
diyagram bu tablonun kimlik doğrulama açısından önemli **seçilmiş** alanlarını
gösterir. Uygulama e-posta ve şifreyle kayıt/giriş yapar. Şifre düz metin olarak
`profiles` tablosuna veya cihazdaki Drift veritabanına yazılmaz. Supabase Auth,
şifrenin özetini adı tarihsel olarak yanıltıcı olan `encrypted_password`
sütununda tutar. `public.profiles.email` profil kopyasıdır; giriş işlemini
`auth.users` yönetir.

| `auth.users` alanı | Tip | Anlamı |
| --- | --- | --- |
| `id` | UUID, PK | Uygulama tablolarındaki `user_id` alanlarının hedefi |
| `email` | VARCHAR(255), NULL olabilir | Hesap e-postası |
| `encrypted_password` | VARCHAR(255), NULL olabilir | Düz şifre değil, şifre özeti; diğer giriş yöntemlerinde boş olabilir |
| `created_at` | TIMESTAMPTZ, NULL olabilir | Auth kaydının oluşturulma zamanı |

Bu dört alan, depomuzdaki migration ile oluşturulmaz. Tipleri Supabase Auth'un
[şema migration'ından](https://github.com/supabase/auth/blob/master/migrations/00_init_auth_schema.up.sql),
şifre özeti açıklaması [Supabase güvenlik belgesinden](https://supabase.com/docs/guides/auth/password-security)
alınmıştır. Görsel Supabase Auth'un bütün iç tablolarını ve sütunlarını saymaz;
canlı projedeki Auth şeması ayrıca sorgulanmamıştır.

`auth.users` kaydı için `profiles` satırı **0 veya 1**, diğer dört tablonun
her birinde **0 veya çok** satır olabilir. Her çocuk satırın tam bir kullanıcı
sahibi vardır. `profiles.user_id` hem birincil hem yabancı anahtardır.

## Tablolar birbirine nasıl bağlanıyor?

Migration SQL'inde tanımlı **bütün gerçek yabancı anahtarlar** aşağıdadır.
Yön, veriyi tutan çocuk sütundan başvurulan birincil anahtara doğrudur.
`user_id` her satırın hangi hesaba ait olduğunu belirtir; kimlik alanından
diğer tablonun profil veya günlük değerleri otomatik olarak kopyalanmaz.

| Çocuk tablodaki kaynak sütun | Başvurduğu sütun | Bir kullanıcı için çokluk | Çocuk tablonun kendi tuttuğu veri |
| --- | --- | --- | --- |
| `profiles.user_id` (PK/FK) | `auth.users.id` (PK) | 0..1 | Ad, e-posta kopyası, ölçüler, hedefler, alerjiler ve rıza bilgileri |
| `food_log_entries.user_id` (FK) | `auth.users.id` (PK) | 0..N | Gün, öğün, yiyecek ve porsiyon, kayıt anındaki kalori/makrolar, kaynak |
| `water_logs.user_id` (FK) | `auth.users.id` (PK) | 0..N | Gün ve bardak sayısı; `(user_id, date)` birlikte UNIQUE |
| `weight_entries.user_id` (FK) | `auth.users.id` (PK) | 0..N | Ölçüm günü, kilogram ve ölçüm zamanı |
| `custom_foods.user_id` (FK) | `auth.users.id` (PK) | 0..N | Kullanıcının tanımladığı yiyecek, porsiyon, besin değerleri, isteğe bağlı barkod |

Beş bağın hepsinde `ON DELETE CASCADE` var. Örneğin yemek kaydı **profil
satırına** bağlanmaz; `food_log_entries.user_id` doğrudan `auth.users.id`'ye
bağlanır. Kullanıcının bütün verileri ortak `user_id` ile aynı hesaba aittir.

Uygulamadaki bazı veri geçişleri **fiziksel SQL FK değildir**:

| Kaynak → hedef | Geçen bilgi | Nasıl çalışıyor? |
| --- | --- | --- |
| `custom_foods` → `food_log_entries` | Ad, marka, porsiyon, kalori ve makrolar | Günlüğe ekleme sırasında değerler hesaplanıp/kopyalanıp yeni yemek kaydına yazılır. `source='custom'`, `source_ref=custom_foods.id` metin olarak tutulur. `source_ref` FK değildir; özel yiyecek değişirse eski günlük satırı kendiliğinden değişmez. |
| Barkod → `custom_foods` / `food_log_entries` | Barkod metni ve bulunan ürünün besin değerleri | Önce `custom_foods.barcode` aranır; yoksa çevrim içi ürün aranır. Kaynak özel yiyecekse `source_ref` onun ID'si, diğer barkod ürünüyse barkod metnidir. Ayrı bir barkod/ürün SQL tablosu yoktur. |
| `weight_entries.kg` → `profiles.weight_kg` | Güncel kilo | `AppState.logWeight()` ölçüm satırını kaydeder, ardından profil kilo değerini günceller. Bulut profil kopyası rıza varsa eşitlenir. Bu işlem FK veya veritabanı trigger'ı değil, uygulama kodudur. |
| `profiles` hedefleri + `food_log_entries` günlük toplamları | Kalori/makro hedefi ile tüketim karşılaştırması | Ana sayfa aynı kullanıcının hedeflerini ve günlük kayıt toplamını okur. Toplam hesaplanan değerdir; ayrı tablo veya FK yoktur. |

![Tablo bağlantıları ve veri akışı](er/denge_iliskiler_ve_veri_akisi.svg)

Cihazdaki Drift/SQLite şema v2 **beş tablo** içerir: `food_log_entries`,
`water_logs`, `weight_entries`, `custom_foods`, `sync_state`. Yerel tablolarda
`user_id` ve tanımlı yabancı anahtar bulunmaz. Profil ve ayarlar SQL tablosu
değil, `SharedPreferences` anahtarlarıdır. Bu nedenle ikinci görsel bir
**yerel veri modeli haritasıdır**; çizgi uydurularak ER ilişkisi gösterilmemiştir.

![Yerel veri modeli](er/denge_yerel_veri_modeli.svg)

## Sistem zaman alanları neden var?

Bu alanlar kullanıcının girdiği ölçüm veya öğün tarihi değil, kaydın yaşam
döngüsü ve senkronizasyon bilgileri. Basit, yalnız tek cihazda çalışan bir
prototipte hepsi zorunlu olmazdı; aşağıdaki durum **mevcut uygulama koduna**
göredir.

| Alan | Mevcut görevi | Şimdiki akıştaki durumu |
| --- | --- | --- |
| `created_at` | Satırın ilk oluşturulduğu zamanı korur; profil ve su satırı buluttan alınırken ilk oluşturma zamanı da korunur. | Günlük ekranının hesabı için zorunlu değil; mevcut şema, ekleme ve senkronizasyon kodu bu alanı bekliyor. |
| `updated_at` | Her değişiklikte yenilenir. `updated_at > synced_at` yerel değişikliği gönderilecek olarak seçer; sunucu eski güncellemeyi reddeder. | Mevcut senkronizasyon için gerekli. |
| `deleted_at` | Kayıt silinince doldurulur; aktif sorgular bu satırı gizler. Silmenin buluta iletilmesini ve geri almayı sağlar. | Mevcut yumuşak silme akışı için gerekli. |
| `synced_at` | Yerelde buluta gönderilmiş son `updated_at` sürümünü tutar; bulut tablosunda bulunmaz. | Mevcut gönderim ve güvenli temizleme için gerekli. |
| `server_updated_at` | Sunucudaki trigger yazar; cihaz yerel kopyasını da saklar. | Bulutta gerçek; çoklu cihazdan değişiklik **çekme** imleci için hazırlanmış, tam çekme akışı henüz uygulanmamış. |
| `logged_at` / `measured_at` | Yemeğin kaydedildiği veya kilonun ölçüldüğü kesin anı tutar. | Kullanıcı olayını ve gün içi sıralamayı temsil eder; `created_at` ile aynı kavram değildir. |

`auth.users.created_at` Supabase'in yönettiği ayrı bir hesap alanıdır. Buradaki
değerlendirme uygulamanın `public` ve yerel kullanıcı tablolarına ilişkindir.

## Yerel SQLite veri sözlüğü

Dört kullanıcı tablosunun (`food_log_entries`, `water_logs`, `weight_entries`,
`custom_foods`) tamamında şu ortak alanlar vardır:

| Alan | SQLite tipi | Kural |
| --- | --- | --- |
| `id` | TEXT | UUID v4, PK |
| `created_at` | INTEGER | Oluşturma zamanı, UTC milisaniye |
| `updated_at` | INTEGER | Son değişiklik zamanı, UTC milisaniye |
| `deleted_at` | INTEGER, NULL olabilir | Yumuşak silme zamanı |
| `synced_at` | INTEGER, NULL olabilir | Buluta gönderilmiş yerel `updated_at` sürümü |
| `server_updated_at` | INTEGER, NULL olabilir | Sunucunun koyduğu zaman damgası |

Aşağıda bu ortak alanlara **ek** sütunlar listelenmiştir:

| Tablo | Ek alanlar | Anahtar ve önemli kural |
| --- | --- | --- |
| `food_log_entries` | `date` TEXT, `meal` TEXT, `food_name` TEXT, `brand` TEXT, `serving_label` TEXT, `amount` REAL, `kcal` INTEGER, `protein_g` REAL, `carbs_g` REAL, `fat_g` REAL, `source` TEXT, `source_ref` TEXT NULL, `logged_at` INTEGER | `date` ve `(date, meal)` indeksleri var; başka tabloya FK yok. |
| `water_logs` | `date` TEXT, `glasses` INTEGER | `date` UNIQUE: cihazda bir gün için bir satır. |
| `weight_entries` | `date` TEXT, `kg` REAL, `measured_at` INTEGER | Aynı güne birden çok ölçüm eklenebilir. |
| `custom_foods` | `name` TEXT, `brand` TEXT, `serving_label` TEXT, `kcal_per_serving` INTEGER, `protein_g` REAL, `carbs_g` REAL, `fat_g` REAL, `category` TEXT, `barcode` TEXT NULL | `barcode` için UNIQUE veya FK yok. |
| `sync_state` | `entity` TEXT PK, `pulled_until` INTEGER | Kullanıcı tablosu değildir; çekme imleci için hazırlanmıştır. |

`date` sütunları cihazın **yerel günü** olan `yyyy-MM-dd` metnini saklar.
Kesin zaman alanları UTC milisaniyedir. `food_log_entries` satırı, yiyecek adı,
porsiyon ve besin değerlerini kayıt anında kopyalar. Katalog değişirse geçmiş
günlük kaydı değişmez. `source_ref`, kaynağa göre özel yiyecek ID'si veya barkod
olabilir; **FK değildir** ve tarif/katalog için çoğu zaman boştur.

### Tarih türünün gerekçesi ve sınırı

`food_log_entries.date`, `water_logs.date` ve `weight_entries.date` bir **takvim
gününü** (`2026-10-14`) ifade eder; saat veya zaman dilimi içermez. Uygulama
[`dateKey()`](../lib/data/db/date_key.dart) ile cihazın yerel gününü sıfır
dolgulu `yyyy-MM-dd` metnine çevirir. Yerel Drift/SQLite şemasında bu üç sütun
`TEXT`, bulut PostgreSQL migration'ında da `TEXT` olarak tanımlıdır. Aynı
anahtarın yerel sorgularda ve senkronizasyonda doğrudan kullanılması mevcut
uygulama tercihidir. Sabit uzunluklu ISO sırasındaki bu biçim, metin sırasıyla
gün sırasını da korur.

Bu, PostgreSQL'de `DATE` bulunmadığı anlamına gelmez. PostgreSQL `DATE` türünü
destekler; yalnız gün tutulan bulut sütunları için daha güçlü bir tip denetimi
sağlayabilir. Mevcut bulut `CHECK` kuralı biçimi denetler, takvim geçerliliğini
denetlemez: örneğin `2026-02-31` biçim kontrolünü geçer. SQLite tarafında da
bu sütunlara takvim geçerliliği kısıtı eklenmemiştir. Bulutu `DATE` türüne
çevirmek mümkünse de migration, su kaydı RPC'si ve istemci dönüşümlerinin
birlikte değiştirilmesini gerektirir; mevcut ER diyagramı yapılmamış bir
dönüşümü göstermez.

`logged_at`, `measured_at`, `created_at` ve `updated_at` ise yalnız gün değil,
**kesin an** saklar: cihazda 64 bit SQLite `INTEGER`, bulutta PostgreSQL
`BIGINT`, değer olarak UTC epoch milisaniyesi. Bu alanlar `date` ile aynı
anlamda değildir.

## Bulut PostgreSQL veri sözlüğü

`food_log_entries`, `water_logs`, `weight_entries` ve `custom_foods`, yerel
kullanıcı tablolarının bulut kopyalarıdır. Alanlar aynı anlamı taşır. Farklar:

- Yerel `id` TEXT, bulutta UUID'dir.
- Bulutta zorunlu `user_id UUID` alanı `auth.users(id)` FK'sidir.
- Yerel `synced_at` yalnızca cihazda bulunur; bulutta yoktur.
- Buluttaki `server_updated_at BIGINT NOT NULL` sunucu trigger'ı tarafından
  verilir; yerelde NULL olabilir.
- Yereldeki zaman alanları INTEGER, bulutta BIGINT'tir.
- `water_logs` için bulut tekillik kuralı yalnız `date` değil,
  **`UNIQUE(user_id, date)`** biçimindedir.

`public` altındaki beş uygulama tablosunun tam alanları ve depomuzdaki migration
dosyasında yazan PostgreSQL
tipleri aşağıdadır. `NULL` işaretli sütunlar isteğe bağlıdır; diğerleri
`NOT NULL` veya birincil anahtar olarak tanımlıdır. Tam alanlı görsel ve
aşağıdaki tablo bütün uygulama sütunlarını kapsar.

| Tablo | Alanlar ve SQL tipleri |
| --- | --- |
| `food_log_entries` | `id UUID` PK; `user_id UUID` FK; `created_at BIGINT`; `updated_at BIGINT`; `deleted_at BIGINT` NULL; `server_updated_at BIGINT`; `date TEXT`; `meal TEXT`; `food_name TEXT`; `brand TEXT`; `serving_label TEXT`; `amount DOUBLE PRECISION`; `kcal INTEGER`; `protein_g DOUBLE PRECISION`; `carbs_g DOUBLE PRECISION`; `fat_g DOUBLE PRECISION`; `source TEXT`; `source_ref TEXT` NULL; `logged_at BIGINT` |
| `water_logs` | `id UUID` PK; `user_id UUID` FK; `created_at BIGINT`; `updated_at BIGINT`; `deleted_at BIGINT` NULL; `server_updated_at BIGINT`; `date TEXT`; `glasses INTEGER` |
| `weight_entries` | `id UUID` PK; `user_id UUID` FK; `created_at BIGINT`; `updated_at BIGINT`; `deleted_at BIGINT` NULL; `server_updated_at BIGINT`; `date TEXT`; `kg DOUBLE PRECISION`; `measured_at BIGINT` |
| `custom_foods` | `id UUID` PK; `user_id UUID` FK; `created_at BIGINT`; `updated_at BIGINT`; `deleted_at BIGINT` NULL; `server_updated_at BIGINT`; `name TEXT`; `brand TEXT`; `serving_label TEXT`; `kcal_per_serving INTEGER`; `protein_g DOUBLE PRECISION`; `carbs_g DOUBLE PRECISION`; `fat_g DOUBLE PRECISION`; `category TEXT`; `barcode TEXT` NULL |
| `profiles` | `user_id UUID` PK/FK; `created_at BIGINT`; `updated_at BIGINT`; `server_updated_at BIGINT`; `name TEXT`; `email TEXT`; `gender TEXT` NULL; `age INTEGER` NULL; `height_cm DOUBLE PRECISION` NULL; `weight_kg DOUBLE PRECISION` NULL; `activity_level TEXT` NULL; `weight_goal TEXT` NULL; `goal_weight_kg DOUBLE PRECISION` NULL; `weekly_pace_kg DOUBLE PRECISION` NULL; `calorie_goal INTEGER` NULL; `protein_goal_g INTEGER` NULL; `carbs_goal_g INTEGER` NULL; `fat_goal_g INTEGER` NULL; `allergies TEXT[]`; `allergy_note TEXT`; `consent_version TEXT` NULL; `consent_at BIGINT` NULL |

Mermaid kaynak dosyasında boşluk içeren SQL tipi `DOUBLE PRECISION`, sözdizimi
gereği `double_precision` olarak, `VARCHAR(255)` ise `varchar_255` olarak
yazılır. SVG, PNG ve PDF görsellerinde tiplerin tam SQL adları kullanılır.

`weight_kg`, ikinci Supabase migration'ı ile `profiles` tablosuna eklenmiştir.
Sunucu `meal`, `source`, kilo, kalori ve bazı profil alanlarında CHECK
kısıtları kullanır. Kullanıcı tablolarında RLS açıktır; oturum açmış kullanıcı
yalnızca kendi `user_id` satırlarını okuyabilir ve yazabilir. İstemcinin fiziksel
DELETE yetkisi yoktur; normal silmeler `deleted_at` ile yayılır. Hesap silme
RPC'si `auth.users` satırını siler ve FK cascade ile bağlı satırlar kaldırılır.

## SQL dışında kalan veriler

| Veri | Saklandığı yer | İlişki yorumu |
| --- | --- | --- |
| Profil, hedefler, alerjiler, sağlık rızası | Cihazda `SharedPreferences`; bulut rızası varsa `profiles` kopyası | Cihazdaki profil SQL satırı değildir. |
| Tema, yazı ölçeği, bildirim ayarı, bulut rızası | `SharedPreferences` | Bulut `profiles` tablosunun parçası değildir. |
| Favori tarifler | `favorite_recipes` adlı StringList | Tarif başlığıyla eşleşir; FK veya ayrı tablo yoktur. |
| Yiyecek kataloğu ve tarifler | `lib/data/mock_data.dart`, `extra_foods.dart`, `more_foods.dart`, `recipes.dart` | Statik uygulama verisidir; SQL tablosu yoktur. |
| Günlük toplam, seri ve rozetler | Kayıtlardan hesaplanır | Türetilmiş değerler için tablo yoktur. |

## Uygulama durumu ve sınırlar

Bulut şeması, push senkronizasyonuna hazırdır ve mevcut kod yerel değişiklikleri
buluta **gönderir**. Profil için ayrı bir karşılaştırma/çekme yolu vardır.
`SyncEngine.pull()` ile günlük, su, kilo ve özel yiyecek satırlarının tam çoklu
cihaz çekme akışı ise henüz uygulanmamıştır (proje planında B5). `sync_state`
tablosunun varlığı, bu özelliğin tamamlandığı anlamına gelmez.

Önceki ["mevcut"](archive/er_mevcut.png) ve
["hedef"](archive/er_hedef.png) görselleri eski geliştirme aşamasını anlatır;
karışmaması için `docs/archive/` altına taşındı. Güncel sunumda yukarıdaki
dosyalar kullanılmalıdır.

## Yeniden üretme ve doğrulama

```powershell
python tool/generate_er_diagrams.py
python tool/generate_full_er_diagrams.py
python tool/generate_field_relationship_diagram.py
python tool/generate_screen_data_journey.py
```

Üretici betikler, önce Drift şema v2'deki beş tabloyu ve sıfır FK durumunu,
Supabase migration dosyalarındaki beş `auth.users` FK'sini, su tekilliğini ve
`profiles.weight_kg` eklemesini kontrol eder. Tam alanlı betik sütun adlarını,
türlerini ve NULL durumlarını kaynak şemadan üretir. Şema değişirse görselin
sessizce eski kalmaması için tablo/sütun sayısı kontrolleri hata verir.
