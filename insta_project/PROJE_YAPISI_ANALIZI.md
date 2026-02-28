# Showstagram Proje İnceleme ve Mimari Tenkik Raporu

Bu doküman, proje yapısını yalnızca “hangi dosya ne yapıyor” düzeyinde değil, aynı zamanda **mimari kalite**, **ölçeklenebilirlik**, **güvenlik**, **bakım maliyeti** ve **sunumda savunulabilir teknik gerekçeler** düzeyinde analiz eder.

---

## 1) Yönetici Özeti (Executive Summary)

Bu proje; Flutter + Firebase tabanında, Instagram benzeri sosyal etkileşim özelliklerini (feed, takip, DM, bildirim, reels, story, onboarding) tek uygulamada birleştiren güçlü bir MVP’dir.

### Güçlü yönler
- Uçtan uca özellik kapsamı geniş (Auth → Feed → DM → Bildirim → Admin).
- Firebase servisleri ile gerçek zamanlı akışlar iyi entegre.
- Cloud Functions tarafında push ve video işleme iş akışları mevcut.
- Terms + Email Verify + Onboarding gibi “ürün olgunluğu” göstergeleri uygulanmış.

### Kritik bulgular
- `lib/services/database_service.dart` dosyası 3073 satır ve birden fazla bounded context’i tek sınıfta topluyor.
- Auth tarafında hibrit/çift yapı var (`screens/auth` aktif, `features/auth` placeholder).
- Güvenlik kurallarında bazı alanlar fonksiyonel olarak doğru ama güvenlik katılığı açısından optimize edilebilir (özellikle profil okuma kapsamı ve create/update şema doğrulama seviyesi).
- Test stratejisi, ürün kompleksliğine göre yetersiz (temel widget test dışında kapsam görünmüyor).

### Genel değerlendirme
- **Fonksiyonel başarı:** Yüksek
- **Mimari olgunluk:** Orta
- **Bakım riski:** Orta-Yüksek
- **Refactor önceliği:** Yüksek (özellikle servis ayrıştırma)

---

## 2) İnceleme Kapsamı ve Metodoloji

Bu rapor aşağıdaki kaynaklara dayanır:

- Kod tabanı (aktif dal): `YZL321-mobil-app-project/insta_project`
- Mobil katman: `lib/`
- Güvenlik: `firestore.rules`, `storage.rules`
- Backend otomasyon: `functions/index.js`
- Proje notları: `PROJE_PLANI.md`, `ADMIN_SYSTEM_README.md`

### Ölçülebilir metrikler (aktif klasör)
- Dart dosya sayısı (`lib`): **73**
- `features` altı Dart dosyası: **30**
- `screens` altı Dart dosyası: **7**
- `services` altı Dart dosyası: **5**
- `database_service.dart` satır sayısı: **3073**
- `functions/index.js` satır sayısı: **656**
- `firestore.rules` satır sayısı: **189**
- `storage.rules` satır sayısı: **50**

> Yorum: Kod tabanı büyüklüğü bir ders projesi/MVP için yüksek; dolayısıyla katman ayrımı ve test kapsamı kritik hale gelmiş.

---

## 3) Sistem Bağlamı (Context View)

### Uygulama, hangi servislerle konuşuyor?
- Firebase Auth: oturum + email doğrulama
- Firestore: kullanıcı, post, sosyal grafik, DM, bildirim, etkileşim verileri
- Firebase Storage: profil/post/story medya dosyaları
- Firebase Messaging + Local Notifications: push ve cihaz içi bildirim
- Cloud Functions:
  - `cleanupExpiredStories` (zamanlanmış)
  - `sendDmPushNotification` (event-driven)
  - `sendSocialPushNotification` (event-driven)
  - `startVideoTranscoding` + `finalizeVideoProcessing`

### Açılış akışının mimari anlamı
1. `main.dart`: bağımlılıkların başlatılması
2. `app.dart` (`_TermsGate`): regülasyon/uyumluluk katmanı
3. `auth_gate.dart`: kimlik doğrulama + e-posta doğrulama + onboarding politikası
4. `MainShell`: ürün fonksiyonlarının çalıştığı çekirdek

Bu sıralama, **policy-before-product** yaklaşımıyla (şartlar/doğrulama/onboarding tamamlanmadan ana ürüne geçiş olmaması) doğru tasarlanmıştır.

---

## 4) Katman Bazlı Mimari İnceleme

## 4.1 Sunum Katmanı (UI)

### `features/*`
- Modern feature-first yaklaşımına yakın.
- Özellikle `feed`, `profile`, `dm`, `search`, `activity` modülleri oldukça zengin.

### `screens/*`
- Legacy + aktif ekranların karıştığı bir katman.
- Auth ekranları (`login/signup/forgot/email-verification`) burada aktif.

### Tenkik
- Mimari safiyet bozulmuş: aynı domain (`auth`) iki farklı dizin felsefesinde yaşıyor.
- Bu durum onboarding/new developer süresini uzatır; “hangi ekran gerçek?” belirsizliği doğurur.

---

## 4.2 Domain + Data Katmanı

### Ana merkez: `database_service.dart`

Bu sınıfın kapsadığı başlıca domainler:
- User profile + presence
- Story lifecycle
- Post lifecycle (oluşturma, silme, caption, hashtag/mention)
- Feed üretimi + ranking + cold start
- Follow graph + sayaç senkronizasyonu
- Like/comment/save
- Block list
- DM thread/message
- Notification üretimi/okunma
- Davranış sinyali toplama (`user_post_signals`, `user_feed_events`)

### Tenkik
- Tek servis, çok sayıda iş kuralı içeriyor (God Service anti-pattern riski).
- Unit test yazımı zorlaşır; bir değişiklikte regresyon olasılığı artar.
- Kod sahipliği belirsizleşir (hangi ekip/kişi hangi alt alanı yönetiyor?).

---

## 4.3 Altyapı Servisleri

### `auth_service.dart`
- Kayıt/giriş/çıkış/şifre sıfırlama başarılı şekilde kapsanmış.
- Kayıtta kullanıcı dökümanı oluşturuyor.
- Admin email listesi hardcoded tutulmuş.

### `storage_service.dart`
- Profil/post/story yükleme işlevleri net.
- Video thumbnail/image variants destekleri mevcut.

### `notification_service.dart`
- FCM token yaşam döngüsü yönetimi var.
- Foreground mesajları local notification’a çeviriyor.
- Payload’a göre sayfa yönlendirmesi yapıyor (DM, profile, post detail, activity).

### `admin_service.dart`
- Yetki kontrol, kullanıcı listeleme, doğrulama, silme, istatistik.
- Rol değiştirme metodunun kasıtlı olarak devre dışı bırakıldığı görülüyor.

---

## 5) Veri Modeli ve Koleksiyon Tasarımı Değerlendirmesi

Kod ve kurallar birlikte değerlendirildiğinde etkin koleksiyonlar:
- `users`, `posts`, `stories`
- `likes`, `comments`, `saves`
- `follows`, `blocks`
- `notifications`
- `dm_threads/{threadId}/messages/{messageId}`
- Sinyal/öneri: `user_post_signals`, `user_feed_events`

### Güçlü yön
- Flat koleksiyon yaklaşımı (like/comment/save) bazı sorguları basitleştiriyor.
- DM alt koleksiyon yapısı okunabilir.

### Tenkik
- Counter alanları (`followers`, `following`, `likes`, `commentCount`) yüksek eşzamanlılıkta hotspot üretebilir.
- Bazı akışlarda istemci tarafı hesaplama/filtreleme yüksek olduğundan Firestore read maliyeti artabilir.

---

## 6) Güvenlik İncelemesi (Kurallar + Uygulama)

## 6.1 Firestore kuralları

Pozitif noktalar:
- `isAuth`, `isOwner`, `isAdmin` helper fonksiyonları var.
- DM thread/message erişimi katılımcı bazlı sınırlandırılmış.
- Like/comment/saves koleksiyonlarında sahibi kontrolü var.

Geliştirme alanları:
- `users` için `allow read: if true;` tüm profil alanlarının herkese açık olmasına yol açıyor.
  - Ders projesi için kabul edilebilir olabilir; üretim için alan bazlı ayrıştırma gerekebilir.
- Bazı `create/update` kurallarında payload şema doğrulaması (allowed keys, type checks) daha sıkı hale getirilebilir.

## 6.2 Storage kuralları

Pozitif noktalar:
- Owner-based write kontrolü doğru kurulmuş.
- MIME + boyut limitleri tanımlı.

Geliştirme alanı:
- Üretim için dosya adı/desen doğrulama ve kötüye kullanım senaryolarına yönelik ek kısıtlar düşünülebilir.

---

## 7) Çalışma Zamanı Akışları (Runtime Flows)

## 7.1 Auth + Onboarding
- Login/signup ekranları: `screens/auth/*`
- Gate mantığı: `core/auth/auth_gate.dart`
- Şartlar kabulü: `TermsProvider` + `TermsOfServiceScreen`
- Onboarding tamamlama: `completeUserOnboarding`

## 7.2 Feed üretimi
- İlk katman: takip edilen kullanıcı postları
- Sinyal katmanı: like/comment/save + feed event
- Cold start katmanı: trend/onboarding-interest odaklı fallback

## 7.3 DM + Push
- DM mesajı Firestore’a yazılır.
- Function tetiklenir (`sendDmPushNotification`).
- Cihazda payload route çözülür.
- Kullanıcı doğrudan DM konuşmasına yönlendirilir.

## 7.4 Video işleme
- Video post oluşturulduğunda transcoding tetiklenir.
- Schedule job finalize eder ve oynatılabilir kaynakları günceller.

---

## 8) Teknik Borç ve Risk Matrisi

| Risk | Etki | Olasılık | Öncelik | Gerekçe |
|---|---|---|---|---|
| `database_service` aşırı büyüklük | Yüksek | Yüksek | P1 | 3073 satır, çoklu domain |
| Auth katmanında çift yapı | Orta | Yüksek | P1 | `screens/auth` aktif + `features/auth` placeholder |
| Yetersiz test kapsamı | Yüksek | Orta | P1 | Feature sayısına göre otomasyon az |
| Kurallarda aşırı açık profil okuma | Orta | Orta | P2 | `users` read herkese açık |
| Counter yarış durumları | Orta | Orta | P2 | yüksek trafik senaryosunda veri tutarlılığı riski |
| Legacy ekranların kalması | Düşük-Orta | Yüksek | P3 | bakım/geliştirici bilişsel yükü artar |

---

## 9) İyileştirme Yol Haritası (Aşamalı Refactor Planı)

## Faz 1 — Mimari Stabilizasyon (1-2 hafta)
Hedef: Mevcut davranışı bozmadan yapıyı netleştirmek.

1. Auth UI tek kaynağa indirgenmeli.
2. `database_service` public API envanteri çıkarılmalı.
3. Legacy/aktif klasörler için naming policy yazılmalı.

Çıkış kriteri:
- “Bu özellik hangi klasörde?” sorusuna tek cevap verilebilmeli.

## Faz 2 — Servis Ayrıştırma (2-4 hafta)
Hedef: God service’i bounded context’lere bölmek.

Önerilen yeni servisler:
- `user_service.dart`
- `post_service.dart`
- `feed_service.dart`
- `social_graph_service.dart`
- `dm_service.dart`
- `notification_data_service.dart`

Çıkış kriteri:
- Her servis tek domain sorumluluğu taşır.
- Public method sayısı servis başına yönetilebilir seviyeye iner.

## Faz 3 — Test ve Güvenlik Sertleştirme (2 hafta)
Hedef: Üretime yakın kalite güvence.

1. Kritik akışlar için integration test:
   - signup/login/onboarding
   - like/comment/follow
   - dm send/read
2. Firestore rules testleri (emulator üzerinden).
3. Hata bütçesi ve logging standardı.

Çıkış kriteri:
- Kritik akış regresyonları otomatik yakalanır.

---

## 10) Sunum İçin Hazır Çerçeve (Hocaya Anlatım Planı)

Bu bölüm doğrudan slaytlaştırılabilir.

### Slayt 1 — Proje Amacı
- Showstagram: sosyal medya çekirdek özelliklerinin Flutter/Firebase ile gerçekleştirilmesi.

### Slayt 2 — Teknoloji ve Mimari
- Flutter + Firebase + Provider + Cloud Functions.

### Slayt 3 — Uygulama Akış Diyagramı
- Main → TermsGate → AuthGate → MainShell → Feature tabs.

### Slayt 4 — Modül Haritası
- `core`, `features`, `screens`, `services`, `functions`.

### Slayt 5 — Kritik Kod Gerçekleri
- 73 Dart dosyası, 3073 satır `database_service`, 656 satır function code.

### Slayt 6 — Güçlü Tasarım Kararları
- Policy gate yaklaşımı, push entegrasyonu, video processing pipeline.

### Slayt 7 — Mimari Tenkik
- God service, çift auth katmanı, test boşlukları.

### Slayt 8 — Güvenlik Değerlendirmesi
- Rule bazlı güçlü taraflar + iyileştirme önerileri.

### Slayt 9 — Ölçeklenebilirlik ve Maliyet
- Firestore read/write yükü, istemci tarafı ranking etkisi.

### Slayt 10 — Refactor Yol Haritası
- Faz 1/2/3 planı, risk ve maliyet dengesi.

### Slayt 11 — Beklenen Kazanımlar
- Bakım kolaylığı, hızlanan geliştirme, düşen regresyon riski.

### Slayt 12 — Sonuç
- Proje çalışır durumda ve güçlü; sürdürülebilirlik için mimari sadeleştirme gerekli.

---

## 11) Dosya Bazlı Hızlı Rehber (Soru → Kaynak)

### “Neden Terms ekranı açılıyor?”
- `lib/app.dart` (`_TermsGate`)
- `lib/providers/terms_provider.dart`

### “Onboarding’e neden düşüyor?”
- `lib/core/auth/auth_gate.dart`
- `lib/features/onboarding/presentation/pages/interests_onboarding_page.dart`

### “Email doğrulama zorunluluğu nerede?”
- `lib/services/auth_service.dart` (`requiresEmailVerification`)
- `lib/screens/auth/email_verification_screen.dart`

### “Feed nasıl hesaplanıyor/sıralanıyor?”
- `lib/services/database_service.dart`
  - `getFeedPosts`, `rankPostsForUser`, `fetchFeedPosts`, `_buildColdStartFeed`

### “DM + push akışı nerede?”
- UI: `lib/features/dm/presentation/pages/*`
- Data: `lib/services/database_service.dart`
- Push backend: `functions/index.js`

### “Admin işlemleri hangi katmanda?”
- UI: `lib/screens/admin/admin_panel_screen.dart`
- Servis: `lib/services/admin_service.dart`

---

## 12) Nihai Değerlendirme

Showstagram, kapsamı geniş ve fonksiyonel olarak güçlü bir uygulama çekirdeği sunuyor.
Öte yandan mimari sürdürülebilirlik açısından en kritik darboğaz, servis katmanındaki merkezileşmedir.

Bu proje, doğru bir refactor planı ve test yatırımıyla ders projesi seviyesinden rahatlıkla “yarı-üretim” kalite seviyesine çıkarılabilir.

---

## Ek Not

Bu rapor, kodun mevcut haline göre hazırlanmıştır. Refactor sonrası dosya dağılımı değişirse, bölüm 4, 8 ve 11’in güncellenmesi önerilir.
