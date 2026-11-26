# İlk üç mockup sayfası: ekran ve veri eşleşmesi

Bu belge, `Denge_ilk_3_sayfa_veri_eslesmeli.pptx` ve PDF sürümünde görünen
alanların uygulamadaki karşılığını açıklar. Tasarımda mevcut uygulama ile
önerilen değişiklik ayrı belirtilir.

## 1. Kapak ve akış

Kapak, kullanıcı verisi girmez veya kaydetmez. Görsel mevcut onboarding
ekranından alınmıştır (`docs/screenshots/onboarding.png`).

## 2. Kayıt ve alerjen seçimi

**Önerilen değişiklik:** Mockup, alerjen seçimini kayıt formunda gösterir.
Mevcut kodda `SignUpScreen` önce Ad Soyad, e-posta ve şifre alır; ardından
`HealthConsentScreen` ayrı sayfada alerjenleri ve açık rızayı alır.

| Ekran alanı | Uygulamanın ilk kaydı | Bulut karşılığı |
| --- | --- | --- |
| Ad Soyad (zorunlu) | Kayıt çağrısındaki `name` kullanıcı metaverisine gönderilir; kurulum taslağına yazılır | Kurulum tamamlanınca `profiles.name TEXT` |
| E-posta (zorunlu) | Supabase Auth hesabı ve kurulum taslağı | `auth.users.email`; kurulum tamamlanınca `profiles.email TEXT` |
| Şifre (zorunlu) | Supabase Auth tarafından işlenir; uygulama profiline yazılmaz | `auth.users.encrypted_password` içinde geri çözülemeyen hash; açık şifre tutulmaz |
| Alerjen seçimi | Cihazdaki `SharedPreferences` anahtarı `user_allergies` | Hesap ve bulut rızası varsa `profiles.allergies TEXT[]` |
| Diğer alerjen | Cihazdaki `SharedPreferences` anahtarı `user_allergy_note` | Hesap ve bulut rızası varsa `profiles.allergy_note TEXT` |
| Sağlık verisi açık rızası | Rıza sürümü ve kabul zamanı cihazda saklanır | Hesap ve bulut rızası varsa `profiles.consent_version TEXT`, `profiles.consent_at BIGINT` |

`profiles.user_id UUID`, hem birincil anahtardır hem de
`auth.users.id UUID` alanına `ON DELETE CASCADE` ile bağlı yabancı anahtardır.
Profil satırı, yalnızca kurulum tamamlandıktan sonra ve oturum ile bulut rızası
varsa eşitlenir. E-posta doğrulaması bekleniyorsa kayıt ekranındaki yeni
bilgiler hemen `profiles` satırı oluşturmuş gibi gösterilmez.

## 3. Kişisel hedef planı

Bu ekran mevcut `SetupGoalScreen` görünümüne dayanır. Örnek görseldeki 65 kg ve
0,5 kg gerçek bir kullanıcıya ait değildir.

| Ekran alanı / işlem | Bulut şemasındaki karşılık | Tür |
| --- | --- | --- |
| Kilo vermek / korumak / almak | `profiles.weight_goal` | `TEXT` (`lose`, `maintain`, `gain`) |
| Hedef kilo | `profiles.goal_weight_kg` | `DOUBLE PRECISION` |
| Haftalık tempo | `profiles.weekly_pace_kg` | `DOUBLE PRECISION` |
| Hesaplanan günlük kalori | `profiles.calorie_goal` | `INTEGER` |
| Hesaplanan protein, karbonhidrat ve yağ hedefleri | `profiles.protein_goal_g`, `carbs_goal_g`, `fat_goal_g` | `INTEGER` |
| Kurulumdaki ilk kilo ölçümü | `weight_entries.kg` | `DOUBLE PRECISION` |

Hedefler önce cihazda `SharedPreferences` içine kaydedilir. İlk kilo ölçümü
yerel `weight_entries` tablosuna yazılır. Hesap ve bulut rızası varsa profil
buluta eşitlenir; kilo kaydı da eşitleme akışına girer. Bulutta
`weight_entries.user_id UUID`, `auth.users.id UUID` alanına yabancı anahtardır.

Kaynak kod: `lib/screens/auth/sign_up_screen.dart`,
`lib/screens/auth/health_consent_screen.dart`,
`lib/screens/setup/setup_goal_screen.dart`,
`lib/data/backend/supabase_auth_service.dart`, `lib/data/app_state.dart`,
`supabase/migrations/20261007140000_initial_schema.sql`,
`supabase/migrations/20261008090000_profile_weight.sql`.
