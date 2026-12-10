# Malzemelerden tarif önerisi

Bu özellik `feature/malzemeden-tarif-onerisi` dalında geliştirilir. Tarif
oluşturma veya dışarıdan içerik çekme yerine uygulamanın mevcut 51 tarifini
eşleştirir. Ağ isteği ve yeni paket gerektirmez.

## Akış

1. Tarifler → **Malzemelerimle tarif bul** veya arama → **Malzemelerimle tarif bul**.
2. Malzemeler aranıp seçilir. Yağ, tuz, su ve baharatlar otomatik eklenmez.
3. İsteğe bağlı öğün, en uzun hazırlama süresi ve kullanılabilen ekipmanlar seçilir.
   Ekipman seçilmezse filtre uygulanmaz. Seçilirse bir hazırlama yönteminin
   bütün ekipmanları bulunmalıdır; alternatif yöntemlerden biri yeterlidir.
4. Önce listelenen malzemeleri tamam olanlar, ardından en fazla üç malzemesi
   eksik olanlar gösterilir. Miktarlar doğrulanmaz. En az bir temel olmayan
   malzeme eşleşmelidir; yalnız tuz veya yağ ile öneri verilmez.
5. Tarif detayı açılır; mevcut favori ve malzeme/adım işaretleme davranışı kullanılır.
6. **Porsiyon ve öğün seç** mevcut yiyecek detayını açar. Yalnız son onayla
   günlük kaydı oluşturulur. Geri dönmek veya öneri görmek kayıt oluşturmaz.

Mevcut tarif listesinden doğrudan açılan detayların eski tek porsiyon ekleme
davranışı korunur. Manuel özel yiyecek ve barkod yolları kullanılabilir.

## Eşleştirme ve veri

| Veri | Kaynak ve kullanım |
| --- | --- |
| Tarif içeriği, süre, besin değerleri | `lib/data/recipes.dart`; başlıklar ve değerler değiştirilmez. Süreler katalogdaki hazırlama süresidir; bekletme süreleri için tarif adımları okunmalıdır. |
| Malzeme kimlikleri, alerjenler, öğün ve ekipman | `lib/data/recipe_pantry_catalog.dart`; her tarif başlığı açık bir malzeme kümesine bağlıdır. Kıyma/kuşbaşı, çiğ/haşlanmış yumurta ve kuru/haşlanmış nohut ayrı tutulur. Hazırlama adımlarındaki ekipman ve alerjenler de değerlendirilir. |
| Öneri sırası | `lib/data/recipe_recommendations.dart`; eksik sayısı, kapsama oranı, kalan kaloriye uyum, protein/kalori oranı, süre ve başlık sırası. Kalori bütçesi sonuçları gizlemez. |
| Kullanıcının malzemeleri ve filtreleri | Ekranın belleğinde; sihirbaz içinde geri gidince korunur, ekran kapatılınca sıfırlanır. Yeni stok veya tarif tablosu açılmaz. |
| Alerjen tercihleri | `AppState.allergies`; mevcut SharedPreferences profili okunur. Seçenekli alerjenlerle eşleşen gerekli veya isteğe bağlı malzemeler varsa tarif çıkarılır. |
| Favoriler | Mevcut SharedPreferences başlık listesi. Yeni favori kaynağı oluşturulmaz. |
| Günlük | Mevcut AppState → repository → `food_log_entries`. Tarifin porsiyon başı değerleri seçilen miktarla çarpılır; `source=recipe`, mevcut tarif kaydındaki gibi `source_ref=NULL`. Kalori ve makrolar malzemelerden yeniden hesaplanmaz. |

Serbest yazılmış alerji notları otomatik yorumlanmaz; ekranda bu sınırlama
gösterilir. Alerjen etiketleri marka, çapraz bulaşma veya malzeme ikamesi için
güvence vermez. Türü belirtilmemiş yulaf, makarna, nişasta gibi ürünlerde
muhafazakâr etiketleme kullanılır. İsteğe bağlı kaymak/tahin gibi eklemeler de
alerjen filtresine dahil edilir, ancak eksik malzeme sayılmaz.

## Doğrulama

Eşleştirme testleri katalog kapsamını, eksikleri, Türkçe aramayı, filtreleri,
alerjenleri ve sıralamayı kapsar. Ekran testleri günlüğe yalnız son onayda
yazılmasını, porsiyon hesabını, geri dönüşleri, favorileri, açık/koyu temayı,
dar ekran ve büyük yazıyı kapsar. Mevcut yiyecek ekleme testleri korunur.

Projenin 351 testi geçti. Yeni akışın açık/koyu temada gerçek Nunito ve Material
yazı tipleriyle alınan widget görüntüleri incelendi. Bu dal için APK veya gerçek
cihaz testi yapılmadı; ana proje klasöründeki önceki APK yeni özelliği içermez.

```powershell
flutter analyze --no-pub
flutter test --no-pub --concurrency=2
```
