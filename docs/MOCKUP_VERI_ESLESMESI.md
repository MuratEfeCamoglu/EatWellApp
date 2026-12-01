# Mockup – veri modeli eşlemesi

## Ekip sunumu: 25 ekran

[Mockup yanında tam tablo alanları](../output/pdf/Denge_Mockup_Yaninda_Tam_Tablolar.pdf),
aynı tabloyu kullanan ekranları 13 sayfada gruplar. Solda ekranlar, sağda
ilgili tabloların tüm sütunları, SQLite/PostgreSQL türleri ve PK/FK işaretleri
bulunur; yeşil satırlardaki ekran numaraları kullanılan alanları gösterir.
`auth.users` Supabase tarafından yönetildiğinden yalnız projeyle ilgili
alanları gösterilir. SQL tablosu olmayan ekranlarda cihaz tercihleri veya
kod içi veri kaynağı ayrı gösterilir.

[Ekip mockupları ile ekran-veri haritası](../output/pdf/Denge_25_Ekran_Mockup_Veri_Haritasi.pdf),
ekip arkadaşının 10 sayfalık [görsel mockup sunumunu](../mockups/Denge_Ekip_Mockuplari_Kaynak.pdf)
her sayfada ilgili işlem, veri alanı, saklama yeri ve ilişki notlarıyla yan yana gösterir.
Son sayfasında [tam ER diyagramı](../output/pdf/Denge_Kayit_Giris_Sonrasi_Zikzak_ER.pdf)
yer alır. Bu 25 ekranın içindeki koyu tema görünümleri aynı veri işlemlerinin
görsel varyantlarıdır; yeni tablo değildir. Kayıt ekranındaki Google düğmesi,
kurulumda gösterilmeyen adımlar, birleşik rıza metni, barkod porsiyon etiketi
ve ayarlardaki yer tutucu satırlar ilgili sayfalarda işaretlenmiştir.

## İlk 12 ekranın ayrıntılı eşleştirmesi

Bu belge `mockups/` klasöründeki on iki ekranın **mevcut kod ve SQL şemasıyla** ilişkisini açıklar. Mockuplardaki kişi, öğün ve ölçüm sayıları örnek veridir; tabloda ayrıca belirtilmedikçe yeni bir tablo önermez.

[12 ekranlık görsel ER eşleştirme PDF'si](../mockups/Denge_12_Ekran_ER_Eslesmesi.pdf),
her mockup'ı ilgili tablo/sütun listesi ve gerçek FK bağlantısının yanında
gösterir. Aşağıdaki tablo aynı eşleştirmenin ayrıntılı metin kaynağıdır.

[Mockup yanında tam tablo ve bağlantı rehberi](../output/pdf/Denge_Mockup_Tablo_ve_Baglanti_Rehberi.pdf),
her ekranı ayrı sayfada solda; kullandığı bulut tablolarının bütün sütunlarını,
ekranda kullanılan alanlar vurgulanmış olarak sağda gösterir. Her tablonun altında
gerçek FK ve verinin sonraki kullanımı açıklanır. Profilin yerel saklama farkı
sayfalarda ayrıca belirtilir.

[Soldan sağa ekran ve veri akışı PDF'si](er/Denge_Ekrandan_Tabloya_Kullanici_Akisi.pdf),
ilk girişten ilerleme/profil ekranlarına kadar sayfa sırasını ve her adımın
okuduğu/yazdığı alanları gösterir. İlk sayfada tüm bulut uygulama tablolarının
sütunları ve türleri bulunur. 2–3. sayfalarda her ekranın okuduğu/yazdığı
tablo ve alanlar doğrudan eşleşir. 4. sayfa bulut tablolarını yakın planda,
5. sayfa yerel SQLite tablolarının tüm sütunlarını gösterir. 6. sayfadaki oklar
ekran → saklama → okuyan ekran veri izidir. Birinci sayfadaki mavi oklar örnek
barkod yolunu izler; tarif ve özel yiyecek bu yolun alternatifleridir.

## Saklama modeli ve gerçek ilişkiler

- Hesap Supabase Auth tarafından yönetilir: `auth.users.id` kimliktir; e-posta ve parola özeti Auth tarafındadır. Parola düz metin olarak `profiles` tablosuna yazılmaz. Kayıt formundaki **Ad Soyad**, uygulamada tek `name` alanıdır.
- Telefonda profil, hedefler, alerjiler ve izin kayıtları `SharedPreferences` içinde; günlük, su, kilo ve özel yiyecekler yerel Drift tablolarındadır.
- Bulut yedekleme için ayrıca izin verilmişse profil `public.profiles` tablosuna, günlük verileri de aynı isimli `public` tablolarına eşitlenir. Hesap açılması tek başına bütün alanların buluta yazıldığı anlamına gelmez.
- Buluttaki beş kullanıcı tablosunun gerçek bağlantısı `user_id → auth.users.id` yabancı anahtarıdır. `profiles.user_id` hem birincil hem yabancı anahtardır. Yerel Drift tablolarında `user_id` ve bu SQL yabancı anahtarları yoktur.
- `food_log_entries.source_ref` metin alanıdır. `source = 'custom'` olduğunda bir özel yiyecek kimliğini taşıyabilir; **SQL yabancı anahtarı değildir**. Tarifler ve favoriler için SQL tablosu yoktur.

## Ekranlar

| No | Mockup | Ekrandaki veri / işlem | Mevcut karşılığı |
|---|---|---|---|
| 01 | Karşılama | Tanıtım ve kayıt yönlendirmesi | Kullanıcı verisi veya tablo kullanmaz. |
| 02 | Kayıt ve alerjen seçimi | Ad Soyad, e-posta, parola, alerjenler, diğer alerji, sağlık verisi rızası | Hesap: `auth.users` (parola özeti Auth yönetiminde). Ad: `profiles.name`; e-posta: Auth e-postası ve profil kopyası `profiles.email`. Alerjenler: `profiles.allergies TEXT[]`, serbest metin: `profiles.allergy_note`. Rıza metin sürümü ve zamanı: `profiles.consent_version`, `profiles.consent_at`. Profil/alerji/rıza önce yerelde tutulur; bulut kopyası ayrı bulut iznine bağlıdır. |
| 03 | Hedef belirleme | Hedef yönü, hedef kilo, haftalık hız | `profiles.weight_goal`, `profiles.goal_weight_kg`, `profiles.weekly_pace_kg`; hesaplanan enerji ve makro hedefleri `profiles.calorie_goal`, `protein_goal_g`, `carbs_goal_g`, `fat_goal_g`. İlk kilo ölçümü `weight_entries` kaydıdır; güncel kilo `profiles.weight_kg` içinde de tutulabilir. |
| 04 | Ana sayfa | İsim, kalori/makro hedefleri, tüketilen miktarlar, su ve seri | İsim/hedefler: `profiles`. Tüketim toplamları: o güne ait `food_log_entries` satırlarından hesaplanır. Su tüketimi `water_logs.glasses` alanındadır. Mockuptaki 2,5 L varsayılan hedeftir. Kullanıcının seçtiği hedef cihaz tercihinde (`water_goal_ml`) saklanır. Seri günlük kayıt tarihlerinden hesaplanır. |
| 05 | Beslenme günlüğü | Tarih, öğün, yiyecek, porsiyon ve besin değerleri | Her satır `food_log_entries` içindeki `date`, `meal`, `food_name`, `serving_label`, `amount`, `kcal`, `protein_g`, `carbs_g`, `fat_g` alanlarına dayanır. Öğün ve gün toplamları satırlardan hesaplanır; kalori hedefi `profiles.calorie_goal` alanıdır. Öğün için ayrı SQL tablosu yoktur. |
| 06 | Kendi yiyeceğini ekle | Ad, marka, porsiyon, kalori, makrolar, kategori | `custom_foods.name`, `brand`, `serving_label`, `kcal_per_serving`, `protein_g`, `carbs_g`, `fat_g`, `category`. Kaydetme özel yiyecek oluşturur; günlüğe ayrıca eklendiğinde `food_log_entries` içinde o andaki besin değerlerinin kopyası saklanır. |
| 07 | Tarif detayı ve günlüğe ekle | Menemen tarifi, malzemeler, favori ve ekleme | Tarif kataloğu `lib/data/recipes.dart` içinde sabittir; tarif/favori SQL tablosu yoktur. Favoriler yerel `SharedPreferences` içinde tutulur. “Günlüğe ekle” işlemi `food_log_entries` satırı oluşturur; `source = 'recipe'`. Tarif ile günlük arasında SQL yabancı anahtarı yoktur. |
| 08 | İlerleme | Kilo grafiği, hedefe yüzde, su yüzdesi, seri | Grafik: `weight_entries` ölçümleri; hedef: `profiles.goal_weight_kg`; su: `water_logs.glasses`; seri: `food_log_entries` tarihlerinden hesaplanır. İlerleme yüzdesi ve grafik için ayrı tablo yoktur. Örnek sayılar tutarlıdır: `(70,0 − 67,8) / (70,0 − 65,0) = %44`; kalan `2,8 kg`; 6/10 bardak = `%60`. |
| 09 | Profil | Ad/e-posta, kilo/hedef, istatistikler, rozetler, ayarlar | Profil alanları: yerel profil ve izin varsa `profiles`; kilo geçmişi: `weight_entries`. Seri, kayıt yapılan gün sayısı ve rozet durumu mevcut günlük/su/makro verilerinden hesaplanır; rozet tablosu yoktur. Bildirim ve ayar tercihleri yerel tercihlerdir. |
| 10 | Yiyecek arama | Öğün hedefi, popüler aramalar, katalog ve kişinin kendi yiyecekleri, hızlı ekleme | Katalog `MockData.searchResults` içinde kodla gelir; kişinin yiyecekleri `custom_foods` satırlarıdır. Arama sorgusu ve kategori filtresi bellektedir; SQL arama tablosu yoktur. Hızlı ekleme `food_log_entries` satırı oluşturur. |
| 11 | Barkodla ürün bulma | Kamerayla okunan kod, ürün ve besin değerleri | Kod önce `custom_foods.barcode` ile eşleştirilir; sonra `MockData.barcodeCatalog` ve gerekirse Open Food Facts üzerinden okunur. Henüz tarama aşamasında SQL kaydı oluşmaz. Mockuptaki `8690504041218`, yerel örnek katalogdaki `Ayran (Şişe)` ürünüdür. Bulunamayan ürün 06 numaralı özel yiyecek formuna barkodla aktarılabilir. Ayrı barkod/ürün SQL tablosu yoktur. |
| 12 | Porsiyon ve öğüne ekleme | Ayran, `1 şişe (250 ml)`, 38 kcal, makrolar ve öğle yemeği | Ekleme `food_log_entries` içinde `meal = 'lunch'`, `food_name`, `serving_label`, `amount = 1`, `kcal = 38`, makrolar, `source = 'barcode'`, `source_ref = '8690504041218'` alanlarını doldurur. `source_ref` barkod metnidir, SQL yabancı anahtarı değildir. |

## Sunumda açıkça söylenmesi gereken farklar

1. **02 numara önerilen birleşik akıştır.** Mevcut Flutter uygulamasında `SignUpScreen` ile `HealthConsentScreen` ayrı ekranlardır. Ayrıca bulut yedekleme izni için ayrı `CloudConsentScreen` vardır. Mockup, aynı veri alanlarını tek ekranda gösteren tasarım önerisidir; uygulanmış akışın ekran görüntüsü olarak sunulmamalıdır.
2. Sağlık rızası metni mockupta kodun `kConsentCheckboxText` değeriyle aynı olacak şekilde düzeltilmiştir. Uygulamadaki aydınlatma metni hâlen yer tutucudur; mockuptaki bağlantı tamamlanmış bir hukuki metnin varlığını kanıtlamaz.
3. **07–09'daki örnek rakamlar gerçek kullanıcı kaydı değil**, veri modeline uygun ve kendi içinde tutarlı gösterim verisidir. Tarif, favori, rozet, seri ve ilerleme için SQL tablosu çizilmemelidir.
4. 11 ve 12'de aynı örnek barkod ve ürün kullanılmıştır. Uygulamadaki barkod sonuç etiketi artık `serving_label` değerini gösterir: örnek katalog ürünlerinde `1 şişe (250 ml)`, Open Food Facts ürünlerinde `100 g`. Böylece etiket ile kaydedilen porsiyon aynı anlama gelir.

## Kontrol edilen kaynaklar

- `supabase/migrations/20261007140000_initial_schema.sql`
- `supabase/migrations/20261008090000_profile_weight.sql`
- `lib/data/db/tables.dart`
- `lib/data/app_state.dart`
- `lib/data/health_consent.dart`
- `lib/data/recipes.dart`
- `lib/data/mock_data.dart`
- `lib/data/product_lookup.dart`
- `lib/screens/auth/sign_up_screen.dart`
- `lib/screens/auth/health_consent_screen.dart`
- `lib/screens/auth/cloud_consent_screen.dart`
- `lib/screens/progress/progress_screen.dart`
- `lib/screens/profile/profile_screen.dart`
- `lib/screens/search/search_screen.dart`
- `lib/screens/diary/barcode_screen.dart`
- `lib/screens/food/food_detail_screen.dart`
