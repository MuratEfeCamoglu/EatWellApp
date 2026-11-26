# Denge mockup: ekran ve veri modeli eşleşmesi

Bu belge [sunumdaki](Denge_ER_eslesmeli_mockup.pptx) veri açıklamalarının kısa
kaynağıdır. Ekranlar kullanıcı verisini önce cihazdaki Drift/SQLite ve
`SharedPreferences` üzerinden okur. Hesap açılıp bulut rızası verilirse ilgili
veriler Supabase tablolarına gönderilir. Bulut günlük/su/kilo/özel yiyecek
satırlarının diğer cihazdan tam çekme akışı henüz uygulanmamıştır.

| Ekran / işlem | Cihazdaki kaynak | Bulut karşılığı | Sunum slaytı |
| --- | --- | --- | --- |
| Kayıt ve giriş | Supabase Auth oturumu | `auth.users` | 8-9 |
| Kişisel plan ve profil | `SharedPreferences` | `profiles` (rıza varsa) | 2, 5 |
| Ana sayfa kalori özeti ve günlük | `food_log_entries` | `food_log_entries` | 1, 3 |
| Ana sayfa su kartı | `water_logs` | `water_logs` | 6 |
| İlerleme ve profil kilo geçmişi | `weight_entries` | `weight_entries` | 5, 8 |
| Özel yiyecek oluşturma ve düzenleme | `custom_foods` | `custom_foods` | 7 |
| Tarif listesi ve favoriler | Kod içindeki tarifler, `SharedPreferences` favorileri | Tarif veya favori tablosu yok | 4 |
| Tarifi günlüğe ekleme | `food_log_entries` (`source = recipe`) | `food_log_entries` | 4 |

## Gerçek referanslar

Bulutta aşağıdaki beş ilişki migration SQL dosyasında `REFERENCES
auth.users(id) ON DELETE CASCADE` olarak tanımlıdır:

- `profiles.user_id` → `auth.users.id` (hem PK hem FK)
- `food_log_entries.user_id` → `auth.users.id`
- `water_logs.user_id` → `auth.users.id`
- `weight_entries.user_id` → `auth.users.id`
- `custom_foods.user_id` → `auth.users.id`

Özel yiyecek günlüğe eklenirken
`food_log_entries.source_ref = custom_foods.id` metin olarak yazılabilir.
`source_ref` bir FK değildir; kayıt, yiyeceğin adını ve besin değerlerini
ayrıca kopyalar. Yerel Drift tablolarında `user_id` ve tanımlı FK bulunmaz.
`sync_state`, arka plan eşitleme imlecidir; kullanıcı ekranına karşılık gelmez.

Kaynaklar: [`tables.dart`](../lib/data/db/tables.dart),
[`initial_schema.sql`](../supabase/migrations/20261007140000_initial_schema.sql),
[`profile_weight.sql`](../supabase/migrations/20261008090000_profile_weight.sql),
[`app_state.dart`](../lib/data/app_state.dart),
[`custom_food_screen.dart`](../lib/screens/food/custom_food_screen.dart),
[`home_screen.dart`](../lib/screens/home/home_screen.dart),
[`profile_screen.dart`](../lib/screens/profile/profile_screen.dart),
[`progress_screen.dart`](../lib/screens/progress/progress_screen.dart).
