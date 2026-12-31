# Denge

**Denge**, Türk mutfağını tanıyan bir kalori ve beslenme takip uygulamasıdır. Amacı, ne yediğini zahmetsizce kaydetmeni, günlük kalori ve makro hedeflerini takip etmeni ve hedef kilona sağlıklı bir tempoyla ulaşmanı sağlamaktır. Mercimek çorbasından menemene, lahmacundan ayrana kadar alıştığın yemekleri bulur; barkod veya fotoğrafla tanır, sana uygun tarifler önerir.

Flutter ile geliştirilmiştir.

<p align="center">
  <img src="docs/screenshots/onboarding.png" width="240" alt="Karşılama ekranı">
  &nbsp;
  <img src="docs/screenshots/home.png" width="240" alt="Ana sayfa">
</p>

## Neler yapabilir?

### Kişiye özel plan
Kayıt formunda alerjenlerini seçebilirsin. Yanıtların sağlık verisi onayında özetlenir; gerekirse düzenleyebilirsin. Yalnızca açık rıza verdikten sonra kaydedilir.

Kısa bir kurulum sihirbazı cinsiyet, yaş, boy, kilo, aktivite düzeyi ve hedefini (kilo vermek, korumak ya da almak) sorar. Kilo adımında vücut kitle indeksini ve olması gereken aralığı gösterir. Kilo verme veya alma hedefinde hedef kilonu ve haftalık tempoyu seçersin; koruma hedefinde mevcut kilon kullanılır. Denge, Mifflin-St Jeor formülüyle bazal metabolizmanı hesaplar, aktivite düzeyine göre günlük enerji ihtiyacını bulur ve buna göre günlük kalori, protein, karbonhidrat ve yağ hedeflerini belirler. Kilo verme veya alma hedefinde hedef kilona tahminen hangi tarihte ulaşacağını da gösterir.

<p align="center">
  <img src="docs/screenshots/setup_goal.png" width="240" alt="Hedef seçimi">
  &nbsp;
  <img src="docs/screenshots/setup_result.png" width="240" alt="Kişisel plan">
</p>

### Günlük ve kalori takibi
- Ana sayfada o gün aldığın ve kalan kaloriyi bir halka grafikte, makroları ilerleme çubuklarında görürsün. Haftalık seri işaretleri gerçek günlük kayıtlarına göre değişir; Alt menüden Günlük, İlerleme ve Tarifler sekmelerine, sağ üstteki baş harflerinden Profil ekranına geçersin.
- **Günlük** ekranında kahvaltı, öğle yemeği, akşam yemeği ve ara öğün ayrı ayrı listelenir. Her öğündeki yiyecekler porsiyonu ve kalorisiyle tek tek görünür.
- Yanlış eklediğin bir yiyeceği **sola kaydırarak silersin**; 4 saniye boyunca **"Geri al"** ile geri getirebilirsin. Bir yiyeceğe dokunarak porsiyonunu ya da öğününü değiştirirsin, kalori ve makrolar buna göre yeniden hesaplanır.
- Geçmiş günler arasında gezinince o günün kayıtlarını görürsün. Bütün kayıtlar cihazdaki veritabanında saklanır; uygulamayı kapatıp açınca hiçbir şey kaybolmaz.
- Günlükteki cam takvim panelinden tarih seçebilirsin. Ay ve gün adları Türkçedir.
- **Su takibi** · Ana sayfadaki Su kartında `−` ve `+` ile 250 ml’lik bardakları çıkarıp ekleyebilirsin. Kalem düğmesinden günlük hedefi litre olarak yazabilir veya 250 ml’lik adımlarla değiştirebilirsin. Varsayılan hedef 2,5 L’dir ve seçimin cihazda saklanır. Yeni gün 0 bardakla başlar.

<p align="center">
  <img src="docs/screenshots/diary.png" width="240" alt="Günlük">
  &nbsp;
  <img src="docs/screenshots/food_detail.png" width="240" alt="Yiyecek detayı">
</p>

### Yiyecek ekleme: arama, barkod ve fotoğraf
- **Arama:** Kategorilere ayrılmış (çorbalar, et yemekleri, kahvaltılıklar, tatlılar…) 222 yiyecek ve içecek, fotoğraflarıyla birlikte. Değeri bir kaynağa dayanmayan yiyecekler **Tahmini** olarak işaretlenir; ayrıntılar [besin değerleri doğrulama belgesinde](docs/katalog-besin-dogrulama.md).
- **Barkod tarama:** Kamerayla ürünün barkodunu okutursun. Ürün önce yerel katalogda, bulunamazsa [Open Food Facts](https://world.openfoodfacts.org/) veritabanında aranır. Ürün kayıtlı ama kalori değeri yoksa bunu ayrıca söyler.
- **Fotoğrafla tanıma:** Yemeğinin fotoğrafını çekersin. Google ML Kit görüntüyü etiketler, Denge en olası eşleşmeleri önerir ve hangisi olduğunu sen onaylarsın.
- **Kendi yiyeceğini ekle:** Aramada sonuç bulunamadığında "Yiyeceği kendin ekle" ile ad, marka, porsiyon, kalori, makrolar ve kategori girip kaydedersin. Arama metni ve seçtiğin öğün forma taşınır. Kaydetmek yiyeceği kendi listene ekler; günlüğe kaydetmek için detay ekranında porsiyon ve öğünü onaylarsın. Kendi yiyeceklerin sonraki aramalarda en üstte çıkar; üzerine basılı tutarak düzenleyebilir ya da silebilirsin. Barkodu tanınmayan bir ürünü de barkoduyla birlikte kaydedebilirsin; bir sonraki taramada doğrudan bulunur.
- Yiyecek detayında miktarı porsiyon ya da gram olarak ayarlar, toplam kaloriyi ve makro dağılımını görür, hangi öğüne ekleneceğini seçersin.

### Tarifler
Hepsi fotoğraflı 51 sağlıklı Türk tarifi var. Tarifleri kahvaltı, çorba, ana yemek gibi kategorilere göre süzebilir, favorilerine ekleyebilirsin. **Sana özel** bölümü, o gün kalan kalorine sığan ve proteini en yüksek tarifleri öne çıkarır. Her tarifte süre, porsiyon, zorluk ve besin değerleri yer alır. Malzeme listesini işaretleyerek, hazırlanış adımlarını tamamladıkça dokunarak ilerlersin. Tek dokunuşla bir porsiyonu günlüğüne ekleyebilirsin.

**Malzemelerimle tarif bul:** Tarifler sayfasındaki kart veya aramanın altındaki "Malzemelerimle tarif bul" düğmesi, mevcut tariflerden öneri bulma akışını açar. Elindeki malzemeleri seçer; istersen öğün, süre ve ekipman filtresi uygularsın. Listelenen malzemeleri tamam olan tarifler ile en fazla üç malzemesi eksik olanlar ayrı gösterilir. Yağ, tuz ve baharatlar evde var kabul edilmez. Eşleşme miktara değil malzeme adına göredir. Profilindeki seçili alerjenlerle eşleşen tarifler çıkarılır; serbest yazılmış alerji notları otomatik değerlendirilmez ve ürün etiketleri ayrıca kontrol edilmelidir. Tarif detayından porsiyon ve öğünü onaylayarak günlüğe ekleyebilirsin. Bu akış çevrimdışı çalışır; yeni tarif üretmez, yeni tablo veya sunucu bağlantısı gerektirmez.

<p align="center">
  <img src="docs/screenshots/recipes.png" width="240" alt="Tarifler">
  &nbsp;
  <img src="docs/screenshots/recipe_detail.png" width="240" alt="Tarif detayı">
</p>

### İlerleme ve profil
- Kilo kartının sağ üstündeki kalemden cam tartı panelini açabilirsin. Numaralı cetvel 0,1 kg adımlarla kayar ve ortadaki ok seçimini gösterir. Sayıya dokunarak elle de girebilirsin. Boy ve kilo kurulum ekranları da aynı cetvel bileşenini kullanır.
- **İlerleme** ekranında kilonu kaydedersin. Bütün ölçümlerin saklanır; grafik son 7 ya da son 30 günü, her gün için o günün son ölçümüyle çizer. Hedefe ne kadar yaklaştığını, seri (streak) sayını ve su hedefini de buradan takip edersin.
- **Seri**, bugünden geriye doğru en az bir yiyecek kaydettiğin ardışık günlerin sayısıdır. Bugün henüz kayıt girmediysen seri bozulmaz, dünden itibaren sayılır.
- **Profil** ekranında kilo verme hedefin, başlangıç / güncel / hedef kilon, kayıt girdiğin gün sayısı ve kazandığın rozetler (İlk adım, 7 gün seri, Su ustası, Protein avcısı) yer alır. Rozetler her zaman gerçek kayıtlarından hesaplanır.

<p align="center">
  <img src="docs/screenshots/profile.png" width="240" alt="Profil">
</p>

### Ayarlar ve erişilebilirlik
- Açık ve koyu tema
- Kartlar, onay pencereleri ve alt panellerde ortak Liquid Glass görünümü
- **Hatırlatıcılar:** Öğün saatlerinde, gün içinde su için ve pazar akşamı haftalık özet için bildirim alabilirsin. Üçünü de ayrı ayrı açıp kapatır, öğün saatlerini kendin seçersin.
- Dört kademeli yazı boyutu (Küçük, Normal, Büyük, Çok büyük)
- Animasyonları azaltma seçeneği
- Profilin, hedeflerin, tercihlerin ve favori tariflerin cihazda saklanır; uygulama yeniden açıldığında kaldığın yerden devam edersin.
- **Bu cihazdaki verileri sil:** Yerel kayıtları ve ayarları temizler; hesabın ve buluttaki yedeğin kalır.
- **Hesabımı sil:** Hesabını, buluttaki yedeğini ve bu telefondaki kopyasını kalıcı olarak siler. Sunucu silmeyi onaylamazsa telefondaki kayıtlara dokunulmaz.
- **Çıkış yap:** Bulut yedekleme açıksa önce son kayıtlar gönderilir, gönderilemezse uyarılırsın. Kayıtların telefonda hesabına bağlı kalır.
- Hesap açmadan kullandığında sağlık ve beslenme verilerin cihazda kalır. Hesap açıp ayrıca bulut rızası verirsen profil ve yerel kayıtların Supabase'e yedeklenir. Başka bir cihazda aynı hesapla girip bulut rızası verince günlük, su, kilo ve kendi yiyeceklerin geri gelir; ekleme, düzenleme ve silmeler cihazlar arasında eşitlenir. Aynı kayıt iki yerde değiştiyse son değişiklik geçerli olur.

## Kullanılan teknolojiler

| Alan | Paket |
| --- | --- |
| Durum yönetimi | `provider` |
| Yerel veritabanı (günlük, su, kilo, kendi yiyeceklerin) | `drift` + SQLite (`drift_flutter`) |
| Basit ayarlar ve profil | `shared_preferences` |
| İsteğe bağlı hesap ve bulut yedekleme | `supabase_flutter` |
| Hatırlatıcılar | `flutter_local_notifications` |
| Grafikler | `fl_chart` |
| Barkod tarama | `mobile_scanner` |
| Fotoğraf çekme / seçme | `image_picker` |
| Görüntü tanıma | `google_mlkit_image_labeling` |
| Ürün veritabanı (Open Food Facts) | `http` |

## Çalıştırma

Flutter SDK (Dart 3.9.2 veya üzeri) gerekir.

```bash
flutter pub get
flutter run
```

Bu komut uygulamayı yalnızca yerel kayıtlarla açar; hesap ve bulut yedekleme seçenekleri görünmez.

### Hesap ve bulut yedekleme ile çalıştırma

1. `env/example.json` dosyasını `env/dev.json` adıyla kopyala.
2. Supabase projenin adresini ve **publishable** anahtarını yaz. Gizli (`sb_secret_...`) anahtarı buraya koyma. `env/dev.json` git'e eklenmez.
3. Sunucu şemasını `supabase/migrations/` altındaki dosyalarla kur.
4. Supabase panelinde **Authentication → URL Configuration → Redirect URLs** listesine `com.denge.denge://login-callback` adresini ekle.
5. Uygulamayı bu ayarlarla başlat:

```bash
flutter run --dart-define-from-file=env/dev.json
```

Barkod tarama ve fotoğrafla tanıma kamera kullandığı için bu özellikleri gerçek bir Android ya da iOS cihazda denemen önerilir.

## Geliştirme

```bash
flutter analyze
flutter test
```

Veritabanı tablolarını veya sorgularını değiştirdiğinde Drift kodunu yeniden üret:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Mimari kararlar, şema değişikliği ve test kuralları [CLAUDE.md](CLAUDE.md) dosyasındadır.

## Proje yapısı

Güncel tablo ilişkileri, alan listeleri ve sunuma uygun görseller için
[ER diyagramı ve veri sözlüğüne](docs/ER_DIYAGRAMI.md) bakabilirsin.

```
lib/
├── data/       # Modeller, uygulama durumu, yiyecek ve tarif verileri, barkod ve fotoğraf tanıma
│   ├── backend/       # Supabase hesap ve senkron bağlantısı
│   ├── db/            # Drift veritabanı, tablolar ve DAO'lar
│   ├── repositories/  # Veritabanı satırları ile uygulama modelleri arasındaki katman
│   ├── stats/         # Günlük özet, seri ve kilo serisi hesapları
│   └── sync/          # Gönderme ve çekme mantığı
├── screens/    # Karşılama, hesap, kurulum, ana sayfa, günlük, arama, tarifler, ilerleme, profil, ayarlar
├── theme/      # Renkler ve açık/koyu tema
└── widgets/    # Ortak bileşenler
assets/
├── foods/      # Yiyecek fotoğrafları
├── recipes/    # Tarif fotoğrafları
└── fonts/      # Nunito yazı tipi
supabase/       # Sunucu şeması ve erişim kuralı testleri
test/           # lib/ yapısını izleyen testler
```
