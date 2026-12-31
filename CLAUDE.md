# Denge (EatWellApp)

Türk mutfağını tanıyan Flutter kalori ve beslenme takip uygulaması (Android + iOS).
Dart paketi: `denge` (`import 'package:denge/...'`).

Kullanıcının günlük kayıtları, su ve kilo geçmişi ile kendi yiyecekleri cihazdaki SQLite
veritabanında (`drift`) saklanır; uygulama her zaman buradan okur. Kullanıcı hesap açıp bulut
rızası verirse veriler Supabase'e yedeklenir (§13). Rıza yoksa hiçbir veri cihazdan çıkmaz.

---

## 2. Komutlar

| İş | Komut |
| --- | --- |
| Drift kod üretimi | `dart run build_runner build --delete-conflicting-outputs` |
| Kod üretimi (izleme) | `dart run build_runner watch --delete-conflicting-outputs` |
| Şema dökümü (migration testi için) | `dart run drift_dev make-migrations` |

Barkod ve fotoğraf özellikleri kamera kullanır, bu yüzden gerçek cihazda denenmeli.
Ortamda `flutter` yoksa komutu çalıştırmış gibi davranma, çalıştırılamadığını açıkça raporla.

---

## 4. Mimari kararlar

1. **Veritabanı:** `drift` + `drift_flutter` (SQLite). Dosya adı `denge.sqlite`, uygulamanın
   belgeler dizininde durur. `drift_flutter`'ın `driftDatabase(name: 'denge')` yardımcısı kullanılır.
2. **Katmanlar** (ekranlar veritabanını hiçbir zaman doğrudan görmez):

   ```text
   Ekranlar ──► AppState ──► Repository ──► DAO ──► Drift / SQLite
   ```

   - **DAO** (`lib/data/db/daos/`): SQL sorguları. Drift tiplerini döner.
   - **Repository** (`lib/data/repositories/`): Drift satırlarını uygulama modellerine çevirir,
     UUID ve zaman damgası üretir.
   - **Senkron** (`lib/data/sync/`, `SyncDao`): Repository'lerin yanında, ayrı çalışır; buluta
     giden ve gelen satırları DAO seviyesinde okur ve yazar (§13.4).
   - **AppState:** Ekranlara veriyi sunar, repository'yi çağırır, `notifyListeners()` yapar.
3. **Senkron sütunları:** Her kullanıcı tablosu §5.1'deki ortak sütunları taşır; bulut senkronu
   bunlara dayanır.
4. **Türetilen değerler saklanmaz:** Günlük kalori ve makro toplamları, seri ve rozetler her zaman
   kayıtlardan hesaplanır. Ayrı bir sayaç tutulmaz.
5. **Kopya, referans değil:** Günlüğe eklenen yiyeceğin adı, porsiyonu, kalori ve makroları kayıt
   anında satıra kopyalanır. Katalogdaki bir değer sonradan değişirse eski günlük kayıtları değişmez.
6. **Tarih kuralı:** Günlük kayıtlarının günü, cihazın **yerel saatine** göre `yyyy-MM-dd` metni
   olarak tutulur (`date` sütunu). Kesin zaman bilgisi ise UTC milisaniye olarak tutulur.
   Gece 23:30'da eklenen yemek o güne ait olur.
7. **Silme:** Kayıtlar fiziksel olarak silinmez, `deleted_at` doldurulur (yumuşak silme). Tüm
   okuma sorguları `deleted_at IS NULL` filtresi uygular. Böylece silme işlemi de diğer cihazlara
   senkronlanır. İstisnalar: veri/hesap silme ve 30 günden eski silinmiş satırların temizliği.

---

## 5. Veri modeli

### 5.1 Tüm kullanıcı tablolarında ortak sütunlar

| Sütun | Tip | Açıklama |
| --- | --- | --- |
| `id` | TEXT, PK | UUID v4, cihazda üretilir (`uuid` paketi) |
| `created_at` | INTEGER | Oluşturulma zamanı, UTC milisaniye |
| `updated_at` | INTEGER | Son değişiklik, UTC milisaniye. Her güncellemede yenilenir |
| `deleted_at` | INTEGER, null olabilir | Doluysa kayıt silinmiş sayılır |
| `synced_at` | INTEGER, null olabilir | Buluta gönderilen sürümün `updated_at` değeri; `null` veya `updated_at`'ten küçükse satır gönderilmeyi bekliyor |
| `server_updated_at` | INTEGER, null olabilir | Sunucunun zaman damgası (şema v2); çekme imleci buna dayanır |

Bu sütunlar Drift'te ortak bir `mixin` ile tanımlanır (`SyncColumns`), her tabloda tekrar yazılmaz.

### 5.2 Tablolar

Şema `lib/data/db/tables.dart` içinde (`food_log_entries`, `water_logs`, `weight_entries`,
`custom_foods`). Koddan anlaşılmayan kurallar:

- `kcal` hesabı `food.caloriesPer100g * amount`. Yani `amount`, `servingLabel` porsiyonunun katı
  ve `caloriesPer100g` aslında porsiyon başı değer gibi kullanılıyor. Bu hesap **olduğu gibi**
  korunur, düzeltmeye kalkışma. Tek yeri `FoodLogEntry.fromFood(...)`.
- Su: günde tek satır (`date` UNIQUE), bardağa dokunmak upsert yapar.
- Kilo: aynı gün birden fazla ölçüm saklanır, grafik her günün **son** ölçümünü kullanır.
  Profildeki `user_weight` (shared_preferences) son ölçümle eşit tutulur.

### 5.6 Veritabanında **olmayacaklar**

- Yiyecek kataloğu (`mock_data.dart`, `extra_foods.dart`, `more_foods.dart`) ve tarifler (`recipes.dart`): kodda kalır.
- Profil, hedefler, tema, yazı boyutu, alerjiler, KVKK onayı: `shared_preferences` içinde kalır.
  Bulut rızası varsa profil, hedefler, alerjiler ve sağlık rızası ayrıca `profiles` tablosuna
  senkronlanır (§13.3); tema, yazı boyutu ve bildirim tercihleri cihazda kalır.
- Günlük toplamlar, seri, rozetler: kayıtlardan hesaplanır, saklanmaz.

---

## 7. Yapılacaklar

Aşama 0–6 (yerel veritabanı geçişi) tamamlandı; ayrıntılar git geçmişinde.

- [ ] (İsteğe bağlı) "Verilerimi dışa aktar": günlük, su ve kiloyu JSON dosyası olarak paylaş.
      Paylaşım için yeni bir paket (`share_plus`) gerekiyor.

---

## 8. Şema değişikliği (migration) kuralları

- Yayınlanmış bir şemayı **asla elle değiştirme**. Her değişiklikte `schemaVersion` bir artırılır,
  `dart run drift_dev make-migrations` çalıştırılır ve `onUpgrade: stepByStep(...)` içine yeni
  adım eklenir (`from1To2` gibi; yardımcı `app_database.steps.dart` dosyasında üretilir).
- Sadece ekleyici değişiklik tercih et: yeni tablo, yeni null olabilir sütun, yeni indeks.
  Sütun silme veya yeniden adlandırma gerekiyorsa önce plan yazıp onay al.
- Her sürüm için `dart run drift_dev make-migrations` ile şema dökümü (`drift_schemas/`) alınır
  ve eski sürümden yeni sürüme geçiş testi yazılır.
- Veritabanı açılırken hata olursa uygulama çökmemeli. Hata loglanır, kullanıcıya Türkçe ve
  anlaşılır bir mesaj gösterilir. Veritabanı dosyası **otomatik silinmez**.

## 9. Kod kuralları

- Kod tanımlayıcıları ve yorumlar **İngilizce**, kullanıcıya görünen metinler **Türkçe**.
- Ekranlar `drift` veya DAO import etmez. Sadece `AppState` ve modellerle konuşur.
- Repository ve DAO metotları "şimdi" değerini parametre olarak alır (`DateTime now`).
  `DateTime.now()` sadece `AppState` gibi en dış katmanda çağrılır. Böylece testler sabit tarihle yazılabilir.
- Kalori her zaman `int` olarak saklanır (`round()`), makrolar `double`.
- Yazma işlemleri `async`. Ekran yazmayı bekleyip hata olursa SnackBar ile Türkçe mesaj gösterir.
- Birden fazla tabloya dokunan işlemler `transaction` içinde yapılır.
- `print` kullanma, geçici hata ayıklama için `debugPrint` kullan ve commit'ten önce sil.
- Mevcut dosyalardaki `///` doc-comment yoğunluğunu koru, yorumlar "neden"i anlatır.
- Yeni ekranlar açık/koyu temada ve "Çok büyük" yazı boyutunda taşmadan çalışmalı.
  Renkler `context.dengeColors` ve `Theme.of(context).colorScheme` üzerinden alınır.

## 10. Test kuralları

- DAO ve repository testleri `AppDatabase.forTesting(NativeDatabase.memory())` ile yazılır ve
  her testten sonra `db.close()` çağrılır.
  Linux'ta host testleri için sistemde `libsqlite3` gerekir (`sudo apt install libsqlite3-dev`).
- `lib/data/` altındaki her yeni saf fonksiyon için birim testi zorunlu: normal durum + en az 1 sınır durumu.
- Tarih mantığı (gün değişimi, seri, ay sonu) her zaman sabit `DateTime` ile test edilir.
- `SharedPreferences` testlerinde `SharedPreferences.setMockInitialValues({})` kullan.
- Ağ çağrıları testte gerçek ağa çıkmaz: HTTP için `MockClient`, hesap ve bulut için
  `test/helpers/` altındaki sahte `AuthService`, `SyncBackend` ve `ReminderScheduler`.
- Test dosyaları `lib/` yapısını aynalar: `lib/data/stats/streak.dart` ↔ `test/data/stats/streak_test.dart`.

## 11. Çalışma kuralları

- Her değişiklikten sonra: `flutter analyze` (0 sorun) ve `flutter test` (hepsi yeşil).
- Bir commit = bir mantıksal adım. Conventional Commits, Türkçe açıklama. Örnekler:
  `feat(db): drift altyapısını ekle`, `feat(diary): günlük kayıtlarını kalıcı yap`,
  `test(stats): seri hesabı testleri`.
- `build/`, `.dart_tool/`, `coverage/` commit edilmez. Drift'in `.g.dart` dosyaları commit edilir.
- Davranış değişince `README.md` içindeki özellik listesi güncellenir.
- Bu dosyada (§7, §13.6) bir aşama bitince ilgili kutucuklar `[x]` yapılır.

## 12. Tuzaklar

- `AppState` tekildir (`AppState.instance`). `main()` önce `reminders`, `auth` ve `syncBackend`
  nesnelerini bağlar, sonra `await AppState.instance.load(db: AppDatabase())` çağırır. Testlerde
  `AppState.forTesting()` kullanılır ve önce yüklenir.
- `addFoodToMeal` imzası 3 ekran tarafından kullanılıyor, imzayı değiştirirsen hepsini güncelle.
- Tarif favorileri **başlığa** göre saklanıyor, tarif başlığını değiştirmek favoriyi kırar.
- Su hedefi `AppState.waterGoalMl` üzerinden okunur, cihaz tercihleri içinde mililitre olarak saklanır ve varsayılanı 2,5 L’dir. `water_logs` gün içinde içilen 250 ml’lik bardakları saklar. Hedefi aşan tüketim de kaydedilebilir.
- `foodImageSlug` ile `tool/fetch_food_images.py` aynı slug kuralını kullanır, birini değiştirirsen diğerini de değiştir.
- Open Food Facts isteklerinde `User-Agent` başlığı zorunlu, kaldırma.
- Kilo, alerji ve beslenme verileri KVKK'ya göre sağlık verisi sayılabilir. Bulut rızası (§13.5)
  verilmeden hiçbir veri cihazdan çıkmaz.

## 13. Bulut senkronizasyonu (Supabase)

Amaç: kullanıcı isterse hesap açar; günlük, su, kilo, kendi yiyecekleri ve profili buluta yedeklenir
ve başka bir cihazda aynı hesapla açınca geri gelir. **Uygulama her zaman yerel veritabanından okur**;
bulut yalnızca arka planda eşitlenen bir kopyadır. Hesap açmak isteğe bağlıdır, hesapsız kullanım
bugünkü gibi tamamen yerel çalışmaya devam eder.

### 13.1 Kararlar

1. **Sağlayıcı:** Supabase (PostgreSQL + Auth + Row Level Security). Bölge **AB (Frankfurt,
   `eu-central-1`)**. Paket: `supabase_flutter`.
2. **Sınır:** `supabase_flutter` sadece `lib/data/backend/` altında import edilir. Senkron mantığı
   `lib/data/sync/` altında saf Dart'tır ve sunucuyla bir arayüz (`SyncBackend`) üzerinden konuşur;
   testler sahte bir backend kullanır. Ekranlar Supabase'i hiç görmez (§9 ile aynı kural).
3. **Anahtarlar:** `SUPABASE_URL` ve `SUPABASE_PUBLISHABLE_KEY` koda yazılmaz, `--dart-define` ile verilir
   (`flutter run --dart-define-from-file=env/dev.json`; `env/` git'e girmez, `env/example.json` girer).
   Publishable key istemcide durabilir, güvenliği RLS sağlar. **Secret key (`sb_secret_...`, eski adıyla `service_role`) asla uygulamaya
   veya depoya girmez.**
4. **Zaman:** Sunucudaki sütunlar yerelle aynı biçimde tutulur (UTC milisaniye, `bigint`), dönüşüm
   gerekmez. Telefon saatleri yanlış olabileceği için "neyi henüz çekmedim" sorusu **sunucunun**
   koyduğu `server_updated_at` ile cevaplanır; istemcinin `updated_at` değeri yalnızca çakışma
   kuralında kullanılır.
5. **Çakışma kuralı:** Son yazan kazanır (`updated_at` büyük olan). Sunucuda bir trigger, gelen
   satırın `updated_at` değeri mevcuttan küçükse güncellemeyi yok sayar; böylece eski bir cihaz
   yeni veriyi ezemez.
6. **Hesap ve cihaz:** Aynı anda tek oturum. Her hesabın ve hesapsız kullanımın kendi veritabanı ve
   ayarları vardır (`AccountPreferences`); hesapsız kayıtlar bir hesaba taşınmaz. Çıkışta önce
   bekleyen kayıtlar gönderilir, gönderilemeyen varsa kullanıcı uyarılır. **Yerel kayıtlar çıkışta
   silinmez:** hesaplar zaten ayrı durur; silmek bulut rızası vermeyenin tek kopyasını, herkesin de
   buluta gitmeyen tercihlerini (favoriler, su hedefi) yok ederdi.
7. **Gönderilmeyenler:** Yemek kataloğu ve tarifler (kodda), tema / yazı boyutu / hareket azaltma,
   bildirim tercihleri (cihaza özgü), tarif favorileri (şimdilik).

### 13.2 Sunucu şeması

Şemanın kendisi `supabase/migrations/*.sql` içinde; her değişiklik yeni bir migration dosyasıdır,
sunucu şeması elle değiştirilmez. Docker olmadığı için uygulama:
`npx supabase db query --linked --project-ref <ref> -f <migration>.sql`, ardından
`npx supabase migration repair <sürüm> --status applied --linked --project-ref <ref>`.
Her migration'dan sonra `supabase/tests/rls_test.sql` (`ALL PASSED` dönmeli; tek transaction,
`ROLLBACK` ile biter, iz bırakmaz) ve `npx supabase db advisors --type security` çalıştırılır.
Advisors'ın `delete_my_account` için verdiği "SECURITY DEFINER" uyarısı bilinçlidir.

Koddan anlaşılmayan kurallar:

- İstemcinin fiziksel silme yetkisi yok (DELETE izni ve politikası yok); silme her zaman
  `deleted_at` ile, fiziksel silme yalnızca `delete_my_account()` içinde.
- Su `(user_id, date)` üzerinde tekildir ve `upsert_water` RPC'siyle yazılır; dönen satırın `id`'si
  yerelde benimsenir (iki cihaz aynı gün için farklı `id` üretebilir).
- `server_updated_at`'i yalnızca sunucudaki trigger yazar; eski `updated_at` taşıyan güncelleme yok
  sayılır.

### 13.3 Durum

Aşama B1–B3 tamamlandı (ayrıntılar git geçmişinde). Alınan ve korunması gereken kararlar:

- Yerel şema v2: `server_updated_at` sütunu ve `sync_state (entity, pulled_until)`; geçiş testleri
  `test/drift/` altında. Oturum açıkken 30 günlük temizlik yalnızca buluta ulaşmış silmeleri
  (`synced_at >= deleted_at`) kalıcı siler.
- Bulut rızası, sağlık verisi rızasından **ayrı ve isteğe bağlıdır** (`AppState.kCloudConsentVersion`,
  `CloudConsentScreen`); reddetmek uygulamanın hiçbir yerini kapatmaz.
- E-posta doğrulama ve şifre sıfırlama `com.denge.denge://login-callback` deep link'iyle uygulamayı
  açar; bu adres Supabase panelinde Authentication → URL Configuration → Redirect URLs listesinde
  olmalı.
- Profil senkronu `decideProfileSync` (son yazan kazanır, hedefsiz bulut profili gerçek profili
  ezmez); kilo geçmişinin kendisi çekmeyle gelir.

### 13.4 Senkron algoritması (`lib/data/sync/sync_engine.dart`)

Bir senkron turu sırayla: **profil → gönder → çek**. Aynı anda tek tur çalışır (kilit).

- **Gönder:** Her tablo için `synced_at IS NULL OR updated_at > synced_at` olan satırlar, en fazla
  100'lük gruplar halinde `upsert` edilir (su için `upsert_water`). Onaylanan her satıra yerelde
  `synced_at = gönderilen updated_at` ve `server_updated_at` yazılır; satır bu arada değiştiyse
  işaretlenmez (B4 kararı). Su RPC'si farklı bir `id` dönerse yerel satır o `id` ile değiştirilir
  (aynı gün için tek satır kuralı korunur).
- **Çek:** Satırlar `(server_updated_at, id)` sırasıyla, 500'lük sayfalarla alınır. Tur,
  `pulled_until`'in 15 sn gerisinden (`SyncEngine.pullOverlap`) başlar: damgasını önce alıp geç
  görünen satır kaçmasın diye. Sayfa sınırında `id` de karşılaştırılır; aynı milisaniyedeki
  satırlar kaybolmaz. Her satır için:
  - Yerelde yoksa eklenir; silinmiş olarak geliyorsa atlanır.
  - Yerelde aynı sürüm varsa dokunulmaz (yoksa her tur ekranları ve zamanlayıcıyı uyandırır).
  - Su satırı `id` ile değil `date` ile eşlenir, sunucunun `id`'si benimsenir.
  - Yerelde varsa ve gelen `updated_at` ≥ yerel `updated_at` ise üzerine yazılır; yerel satır daha
    yeniyse dokunulmaz (bir sonraki gönderimde o kazanır).
  - `deleted_at` dolu gelen satır yerelde de yumuşak silinir.
  - Yazılan her satırda `synced_at = updated_at` olur, böylece geri gönderilmez.
  - Sayfa bitince `pulled_until` güncellenir. Hepsi tek `transaction` içinde (§9).
  - İstekten sonra hesap ve rıza yeniden kontrol edilir; değiştiyse sayfa atılır.
- **Saat farkı:** Düzenlemeler `updated_at`'i `stampEdit` ile yazar (şimdi veya eski değer + 1,
  hangisi büyükse). Saati geri kalmış telefondaki düzenleme böylece eski sayılmaz.
- **Ekranlar:** Tur bitince `AppState._showSyncedRows` su, kilo, kendi yiyecekleri ve seriyi
  yeniden okur. `_serializeAccountWork` içine alınmaz (hesap değişimi orada turun bitmesini bekler,
  kilitlenir). Profil kilosu son ölçümden alınır.
- **Ne zaman:** uygulama açılınca, öne gelince, her yazmadan 5 sn sonra (art arda yazmalar
  birleşir) ve Ayarlar → Bulut yedekleme'deki **"Şimdi eşitle"** ile. Ağ hatasında artan
  aralıklarla (30 sn, 1 dk, 2 dk … en fazla 15 dk) tekrar denenir.
- **Durum:** `AppState.syncStatus` (`off / pending / syncing / upToDate / error`; ekranda
  Kapalı / Açık / Eşitleniyor… / Güncel / Eşitlenemedi) ve `lastSyncedAt`. Sunucu bir satırı
  reddederse veya profil gönderilemezse durum "Güncel" olmaz, tur yeniden denenir.
- Repository'ler değişmez: senkron, `SyncDao`'daki ayrı sorguları kullanır (`dirtyRows`,
  `markSynced`, `adoptServerWater`, `applyRemote`).

### 13.5 KVKK

- Sağlık verisi (kilo, alerji, beslenme) **yurt dışına (AB) aktarılacağı** için ayrı ve açık rıza
  gerekir: `CloudConsentScreen`, sürümü `AppState.kCloudConsentVersion` (sağlık verisi rızasının
  `kConsentVersion`'ından ayrı; metin önemli ölçüde değişirse bu sürüm artırılır). Rıza verilmeden
  **hiçbir veri gönderilmez**; kullanıcı hesap açsa bile reddederse uygulama yerel çalışmaya devam eder.
- Rıza Ayarlar → Bulut yedekleme'den geri alınabilir; senkron durur, yedek bulutta kalır.
- **"Hesabımı sil"** (`AppState.deleteAccount`): önce `delete_my_account()`, sonra o hesabın yerel
  kopyası (`wipeAllData` ardından `VACUUM`: SQLite silinen satırları dosyada okunur bırakır), en
  son oturum. Sunucu onaylamazsa yerelde hiçbir şey silinmez ve kullanıcıya söylenir.
  Oturum en son kapanır ki yarıda kalan silme tekrarlanabilsin (RPC tekrar çağrılabilir). Bulut
  rızası geri alınmış olsa da çalışır.
- **"Bu cihazdaki verileri sil"** (`deleteAllData`): yalnızca açık profilin yerel kopyası; hesap ve
  bulut yedeği durur, rıza yeniden verilirse kayıtlar geri gelir. Pencere bunu söyler.
- Sınır: hesap silinince başka telefonlardaki yerel kopya o telefonda kalır.
- Gizlilik metninde: hangi veriler, nerede (Supabase, AB), ne kadar süre, nasıl silinir.

### 13.6 Aşamalar

Her aşama kendi başına çalışır durumda biter (§7'deki kurallarla aynı): `flutter analyze` temiz,
`flutter test` yeşil, hesapsız kullanım bozulmamış.

#### Aşama B4: Gönderme (yedekleme)

- [x] `SyncBackend` arayüzü, `SupabaseSyncBackend` uygulaması, `SyncEngine.push()`.
      Kararlar: `synced_at`'e gönderim anı değil **gönderilen `updated_at`** yazılır ve yalnızca satır
      hâlâ o değerdeyse (`SyncDao.markSynced`); gönderim sırasında yapılan düzenleme kaybolmaz.
      Sunucunun reddettiği satır (`SyncRejected`) tek başına atlanır, diğerlerini kilitlemez.
      Tetikleme, kullanıcı tablolarının değişiklik akışından gelir (yeni yazma yolları da kapsanır);
      gönderilecek satır yoksa ağa çıkılmaz. `row_mappers_test` sütun adlarını migration
      dosyalarıyla karşılaştırır.
- [x] Tetikleyiciler (§13.4) ve Ayarlar'da durum + "Şimdi eşitle".
- [x] İlk girişte hesapsız biriken kayıtların yüklenmesi.
- [x] **Testler (sahte backend, sabit saat):** kirli satırlar gidiyor ve `synced_at` doluyor; ağ
      hatasında hiçbir satır "gönderildi" sayılmıyor; 250 satır 3 grup halinde gidiyor; su `id`
      değişimi yerelde uygulanıyor.

**Kabul:** İnternet kapalıyken yiyecek ekle → interneti aç → kayıt Supabase tablosunda görünüyor.

#### Aşama B5: Çekme ve çoklu cihaz

- [x] `SyncEngine.pull()`, `sync_state`, sayfalama.
- [x] Silmelerin yayılması; 30 gün temizliğinin `synced_at` koşulu.
- [x] **Testler:** yeni satır ekleniyor; eski `updated_at` yerel yeni veriyi ezmiyor; silme
      yayılıyor; yarıda kesilen çekme bir sonraki turda kaldığı yerden devam ediyor; aynı gün iki
      cihazdan su tek satıra iniyor.

**Kabul:** İki telefonda aynı hesap: birinde eklenen, düzenlenen ve silinen yiyecek diğerinde de
aynı oluyor; su ve kilo da eşitleniyor. (Sahte bulutla test edildi; iki gerçek telefon ve canlı
Supabase ile deneme bekliyor.)

#### Aşama B6: Oturum kapatma ve hesap silme

- [x] Çıkış: önce gönder, gönderilemeyen veri varsa uyar; yerel kayıtlar kalır (§13.1.6).
- [x] "Hesabımı sil": `delete_my_account()` + yerel silme (§13.5).
- [x] README ve gizlilik metni güncellenir (`kConsentVersion` = `health-data-v3`).
- [x] **Testler:** gönderilmemiş veri varken çıkış uyarısı; sunucu silmesi başarısızsa yerel veri
      duruyor.

**Kabul:** Hesap silinince Supabase'te o kullanıcıya ait satır kalmıyor ve uygulama hesapsız profile
(kurulmamışsa karşılama ekranına) dönüyor. (Sahte bulutla test edildi; canlı Supabase'te deneme
hesabıyla deneme bekliyor.)

### 13.7 Tuzaklar

- Yeni bir tablo eklerken RLS'yi açmayı unutmak, tüm kullanıcıların verisini açığa çıkarır. Her
  migration'da RLS testi şart.
- `server_updated_at`'i istemci yazamaz; çekme imleci istemcinin saatine **asla** dayanmaz.
- `date` sütunları cihazın yerel gününe göre (§4.6). Kullanıcı saat dilimi değiştirince geçmiş
  günler kaymaz; bu bilinçli bir karardır.
- Senkron turu veri silme, hesap silme veya çıkış sırasında çalışmamalı: `deleteAllData`,
  `deleteAccount` ve `signOut` önce zamanlayıcıyı iptal eder, sonra süren turun bitmesini bekler.
  Bu yüzden istekler 30 sn ile sınırlıdır (`SupabaseAuthService.initialize`).
- Çıkıştan önceki gönderme (`sendBeforeSignOut`) `_changeAccount`'tan **önce** çalışmalı; içeride
  senkron kapalıdır.
- Supabase istemcisi testlerde gerçek ağa çıkmaz (§10); senkron testleri sahte `SyncBackend` ile.
