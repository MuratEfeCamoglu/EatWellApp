# Tasarım karşılaştırması

[Karşılaştırma PDF'si](../pdf/Denge_Eski_Yeni_Tasarim_Karsilastirmasi.pdf) A4 yatay,
9 sayfadır. 17 ekran veya panelin önceki ve güncel görünümü yan yana gösterilir.
Son sayfada ayrıca Android emülatöründen alınmış güncel kilo ve takvim panelleri vardır.

## Görüntülerin kaynağı

- Eski kaynak: `24fb714b8c2fdd3ccc267e3f7748bb4f7f434188` Git sürümü.
- Yeni kaynak: görüntülerin alındığı andaki çalışma ağacı.
- `before/` ve `after/` görüntüleri gerçek Flutter ekran ve bileşenlerinin izole
  `flutter_test` projelerinde çizdirilmesiyle üretildi; yeniden çizilmiş mockup değildir.
- İki sürümde de aynı örnek profil, tarih, günlük kaydı ve hedefler kullanıldı.
  Ekran alanı 390 x 844, piksel oranı 2, PNG boyutları 780 x 1688'dir.
- Nunito, Material Icons ve Android'in varsayılan Roboto yazı tipleri yüklendi.
  Test ortamındaki Ahem yer tutucusu yerine, açıkça yazı tipi belirtilmeyen
  paragraflara çizim aşamasında Roboto varsayılanı verildi.
- Test çiziminde cam yüzeyin bulanıklık yedeği kullanılır. Cihazdaki GPU kırılması
  farklı görünebilir; PDF'nin sonundaki iki emülatör görüntüsü cihaz görünümünü gösterir.
- Fotoğraf eşleşmesi paneline erişim için yalnızca geçici kaynak kopyalarında bir
  sarmalayıcı eklendi. Panelin kendi uygulaması değiştirilmedi.
- Örnek veriler test belleğinde tutuldu. Bu görüntüleme işlemi emülatördeki kullanıcı
  kayıtlarını değiştirmedi. `capture_manifest.json` örnek veri ve kaynak bilgisini içerir.

## Yeniden üretim

Depo kökünde `python tool/prepare_design_comparison.py` komutu önceki Git sürümünü
ve güncel kaynakları üst klasördeki `.denge-design-comparison/before` ve `after`
dizinlerine hazırlar. Eski sürüm `capture_manifest.json` içindeki commit'ten alınır;
bu dosya yoksa `HEAD` kullanılır. Yeni görüntüler komut çalıştırıldığı andaki
çalışma ağacından üretilir; arşivlenmiş görüntüler önceki yakalama anını gösterir.

Her kopyada `flutter pub get --offline` çalıştırılır. Ardından `before` kopyasında:

```powershell
flutter test --no-pub test/capture_designs_test.dart --dart-define=CAPTURE_DIR=C:/Users/yakut/Documents/Codex/bitirme/EatWellApp/output/design-comparison/before
```

`after` kopyasında:

```powershell
flutter test --no-pub test/capture_designs_test.dart --dart-define=AFTER=true --dart-define=CAPTURE_DIR=C:/Users/yakut/Documents/Codex/bitirme/EatWellApp/output/design-comparison/after
```

Yakalama şablonu `tool/visual_comparison_capture.dart.txt` dosyasıdır. Normal proje
testlerine dahil edilmemesi için `.txt` uzantısı kullanılır. İki sürümde de 17 yakalama
testi geçti. PDF, depo kökünde `python tool/build_design_comparison.py` ile üretilir.
PDF üretiminde kullanılan ek emülatör görüntüleri `emulator/denge-weight-glass.png` ve
`emulator/denge-calendar-glass.png` dosyalarıdır. PDF'nin 9 sayfası Poppler ile PNG'ye
çevrilerek görsel olarak kontrol edildi.
