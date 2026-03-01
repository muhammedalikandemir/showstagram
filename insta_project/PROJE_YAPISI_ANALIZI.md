# Showstagram — Kapsamlı Proje Mimarisi ve Teknik Analiz Raporu

> **Güncelleme:** Mart 2026 — Tüm dizin yapısı, bağımlılıklar ve kod analizleri canlı kaynak üzerinden doğrulanmıştır.

Bu doküman projeyi üç boyutta ele alır:
1. **Yapısal harita** — Her dizin ve dosya nedir, ne iş yapar?
2. **Mimari değerlendirme** — Katmanlar arası bağımlılık, tasarım kalıpları, teknik borç.
3. **Savunulabilir teknik gerekçeler** — Sunum/sınav ortamına hazır argümanlar.

---

## 1) Yönetici Özeti (Executive Summary)

Showstagram; Flutter 3 + Firebase ekosistemi üzerinde geliştirilmiş, Instagram çekirdeğini (feed, takip grafı, DM, bildirim, reels, story, onboarding) tek uygulamada sunan kapsamlı bir MVP'dir.

### Güçlü Yönler

| Alan | Açıklama |
|------|----------|
| Özellik genişliği | Auth → Feed → Reels → DM → Bildirim → Admin → Onboarding zinciri uçtan uca çalışır |
| Gerçek zamanlı entegrasyon | Firestore `StreamBuilder` ile anlık feed, DM ve bildirim güncellemeleri |
| Video pipeline | Upload → Cloud Function transcoding → HLS/MP4 çıktı → thumbnail ile tam işleme akışı |
| Push mimarisi | FCM token yönetimi + Cloud Functions event-driven tetikleyici + sayfa yönlendirmeli payload |
| Ürün olgunluğu | ToS kabulü + e-posta doğrulama + onboarding ilgi seçimi → ürüne giriş koruması |
| Tema sistemi | Light / Dark / High-Contrast temalar, SharedPreferences kalıcılığı, `ThemeProvider` |
| Çoklu dil | Türkçe / İngilizce desteği, `flutter_localizations` + `LanguageProvider` |
| Rol sistemi | `user` / `admin` / `developer` enum, Firestore security rules ile entegre |

### Kritik Bulgular

| # | Bulgu | Etki |
|---|-------|------|
| 1 | `database_service.dart` — 3 073 satır, çoklu domain tek sınıfta | Bakım, test ve yeni geliştirici oryantasyon maliyeti çok yüksek |
| 2 | Auth katmanı ikiye bölünmüş: `screens/auth` (aktif), `features/auth` (placeholder) | "Hangi dosya gerçek?" sorusu belirsizliği artırıyor |
| 3 | `users` koleksiyonunda `allow read: if true` | Tüm profil alanları giriş yapmayan kullanıcılara da açık |
| 4 | Test kapsamı yalnızca temel widget testi | 73 Dart dosyası için sıfır regresyon güvencesi |

### Genel Değerlendirme

| Boyut | Puan | Açıklama |
|-------|------|----------|
| Fonksiyonel başarı | ★★★★☆ | Özellikler çalışır durumda |
| Mimari olgunluk | ★★★☆☆ | Feature-first yönünde ilerliyor ama tam uygulanmamış |
| Bakım riski | ★★☆☆☆ | God service ve yetersiz test ciddi risk |
| Güvenlik olgunluğu | ★★★☆☆ | İskelet doğru, profil okuma kısıtlanmalı |

---

## 2) Ölçülebilir Metrikler

| Metrik | Değer |
|--------|-------|
| Toplam Dart dosyası (`lib/`) | **73** |
| `features/` altı Dart dosyası | **30** |
| `screens/` altı Dart dosyası | **7** |
| `services/` altı Dart dosyası | **5** |
| `database_service.dart` satır sayısı | **3 073** |
| `functions/index.js` satır sayısı | **656** |
| `firestore.rules` satır sayısı | **193** |
| `storage.rules` satır sayısı | **50** |
| Özellik modülü sayısı (`features/`) | **8** |
| Paylaşılan widget sayısı (`shared/widgets/`) | **10** |
| Tema dosyası sayısı | **4** (light, dark, high-contrast, app_theme) |
| Bağımlılık paketi sayısı | **18 (prod) + 3 (dev)** |

---

## 3) Tam Dizin Yapısı ve Dosya Haritası

```
lib/
├── main.dart                        ← Uygulama giriş noktası; Firebase başlatma, Provider ağacı
├── app.dart                         ← MaterialApp kurulumu, _TermsGate, MainShell (alt navigasyon)
├── firebase_options.dart            ← Firebase platform konfigürasyonu (auto-generated)
│
├── core/                            ← Teknik altyapı; özellik bilgisi içermiyor
│   ├── auth/
│   │   └── auth_gate.dart           ← Auth + email doğrulama + onboarding politika kapısı
│   ├── constants/
│   │   ├── app_assets.dart          ← Statik asset yolları
│   │   ├── app_colors.dart          ← Marka renk paleti (Cyan #18E0FF, Purple, Pink, Orange)
│   │   ├── app_sizes.dart           ← Boşluk/boyut sabitleri
│   │   └── input_limits.dart        ← Kullanıcı girdisi karakter limitleri
│   ├── data/
│   │   └── mock_data.dart           ← Geliştirme/test için örnek veri
│   ├── models/                      ← Core katman küçük modelleri
│   │   ├── highlight_item.dart
│   │   ├── post_item.dart
│   │   └── story_item.dart
│   ├── navigation/
│   │   └── app_route_observer.dart  ← Rota takip gözlemcisi (analytics/log)
│   ├── theme/
│   │   ├── app_theme.dart           ← Merkezi tema fabrikası (light/dark dağıtımı)
│   │   ├── light_theme.dart         ← Aydınlık tema detayları
│   │   ├── dark_theme.dart          ← Karanlık tema detayları
│   │   └── high_contrast_theme.dart ← Yüksek kontrast erişilebilirlik teması
│   └── utils/
│       └── responsive.dart          ← Ekran boyutuna göre uyarlanabilir yardımcılar
│
├── features/                        ← Özellik bazlı (feature-first) modüller
│   ├── activity/
│   │   └── presentation/pages/
│   │       └── activity_page.dart   ← Bildirim/aktivite akışı ekranı
│   ├── auth/
│   │   └── presentation/            ← PLACEHOLDER: içi boş, aktif auth screens/ içinde
│   ├── dm/
│   │   └── presentation/pages/
│   │       ├── dm_inbox_page.dart   ← DM sohbet listesi
│   │       └── dm_chat_page.dart    ← Tekil sohbet ekranı
│   ├── feed/
│   │   ├── presentation/pages/
│   │   │   ├── home_page.dart       ← Ana akış; story bar + post kartları
│   │   │   └── post_detail_page.dart← Gönderi detayı ve yorum paneli
│   │   └── presentation/widgets/
│   │       ├── post_card.dart       ← Beğeni/yorum/kaydet aksiyonları dahil kart
│   │       ├── story_bubble.dart    ← Story daire balonu
│   │       ├── comments_bottom_sheet.dart  ← Alt sayfa yorum listesi
│   │       ├── inline_comments_panel.dart  ← Detay içi yorum paneli
│   │       └── mention_text.dart    ← @mention / #hashtag renkli metin
│   ├── onboarding/
│   │   └── presentation/pages/
│   │       └── interests_onboarding_page.dart ← İlgi alanı seçimi (soğuk başlatma feed verisi)
│   ├── profile/
│   │   ├── presentation/pages/
│   │   │   ├── profile_page.dart        ← Giriş yapmış kullanıcı profili
│   │   │   ├── user_profile_page.dart   ← Başka kullanıcı profili
│   │   │   ├── edit_profile_page.dart   ← Profil düzenleme
│   │   │   ├── create_post_page.dart    ← Yeni gönderi oluşturma (foto/video)
│   │   │   ├── story_viewer_page.dart   ← Story görüntüleyici
│   │   │   ├── follow_list_page.dart    ← Takipçi/takip edilen listesi
│   │   │   └── settings/
│   │   │       ├── account_settings_page.dart       ← Hesap/şifre/e-posta
│   │   │       ├── app_preferences_page.dart        ← Tema, dil, bildirim tercihleri
│   │   │       ├── blocked_users_page.dart          ← Engellenen kullanıcılar
│   │   │       ├── liked_posts_page.dart            ← Beğenilen gönderiler
│   │   │       ├── saved_posts_page.dart            ← Kaydedilen gönderiler
│   │   │       ├── commented_posts_page.dart        ← Yorum yapılan gönderiler
│   │   │       └── onboarding_interests_page.dart   ← İlgi alanlarını yeniden düzenleme
│   │   └── presentation/widgets/
│   │       └── profile_stat.dart        ← Gönderi/Takipçi/Takip sayaç widget'ı
│   ├── reels/
│   │   └── presentation/pages/
│   │       └── reels_page.dart      ← Dikey video akışı (TikTok tarzı)
│   └── search/
│       └── presentation/pages/
│           ├── search_page.dart         ← Kullanıcı/gönderi arama
│           └── hashtag_posts_page.dart  ← Hashtag'e ait gönderiler
│
├── models/                          ← Global veri modelleri
│   ├── user_model.dart              ← UserModel: uid, username, rol, onboarding, sayaçlar
│   ├── post_model.dart              ← PostModel: medya türü, video variants, HLS bilgisi
│   ├── dm_thread_model.dart         ← DM iş parçacığı modeli
│   └── dm_message_model.dart        ← Tekil DM mesaj modeli
│
├── providers/                       ← Uygulama geneli durum (Provider pattern)
│   ├── theme_provider.dart          ← ThemeMode yönetimi, SharedPrefs kalıcılığı
│   ├── language_provider.dart       ← Locale (tr/en) yönetimi, SharedPrefs kalıcılığı
│   └── terms_provider.dart          ← ToS kabul durumu, SharedPrefs kalıcılığı
│
├── screens/                         ← Legacy + aktif ekranlar (auth aktif, diğerleri eski)
│   ├── auth/
│   │   ├── login_screen.dart            ← Giriş ekranı
│   │   ├── signup_screen.dart           ← Kayıt ekranı
│   │   ├── forgot_password_screen.dart  ← Şifre sıfırlama
│   │   └── email_verification_screen.dart ← E-posta doğrulama bekleme ekranı
│   ├── admin/
│   │   └── admin_panel_screen.dart      ← Admin kontrol paneli
│   ├── home/                            ← (legacy, aktif değil)
│   └── terms/
│       └── terms_of_service_screen.dart ← Kullanım şartları ekranı
│
├── services/                        ← Backend iletişim katmanı
│   ├── database_service.dart        ← ⚠️ 3073 satır — tüm Firestore işlemleri (God Service)
│   ├── auth_service.dart            ← Firebase Auth işlemleri, kullanıcı oluşturma
│   ├── storage_service.dart         ← Firebase Storage: profil/post/story yükleme
│   ├── notification_service.dart    ← FCM token, foreground mesaj → local bildirim, rota
│   └── admin_service.dart           ← Kullanıcı listesi, doğrulama, silme, istatistik
│
├── shared/
│   └── widgets/                     ← Özellik bağımsız paylaşılan widget'lar
│       ├── avatar.dart              ← Profil fotoğrafı dairesi
│       ├── story_aware_avatar.dart  ← Story halkalı avatar
│       ├── bottom_nav_bar.dart      ← Alt navigasyon çubuğu
│       ├── adaptive_page_container.dart ← Responsive sayfa kapsayıcı
│       ├── network_video_player.dart    ← HLS/MP4 video oynatıcı
│       ├── video_cover_image.dart       ← Video önizleme kapak görseli
│       ├── asset_image_grid.dart        ← Izgara görsel galerisi
│       ├── auto_shrink_text.dart        ← Otomatik küçülen metin
│       ├── user_role_badges.dart        ← Admin/Developer rozet badge'leri
│       └── gothic_action_icons.dart     ← Özelleştirilmiş aksiyon ikonları
│
├── l10n/                            ← Yerelleştirme (ARB) dosyaları
│
└── widgets/
    └── theme_toggle_button.dart     ← Tema değiştirme butonu widget'ı
```

---

## 4) Uygulama Açılış Akışı (Startup Sequence)

```
main()
  ├─ WidgetsFlutterBinding.ensureInitialized()
  ├─ Firebase.initializeApp()          ← firebase_options.dart ile platform bağımlı yapılandırma
  ├─ NotificationService.initialize()  ← FCM kanallar + foreground handler
  └─ MultiProvider(
        ThemeProvider    ← SharedPrefs'ten tema modu yükler
        LanguageProvider ← SharedPrefs'ten locale yükler
        TermsProvider    ← SharedPrefs'ten ToS kabulünü yükler
        child: App()
     )
         │
         ▼
      App (MaterialApp)
         │  themeMode ← ThemeProvider
         │  locale    ← LanguageProvider
         └─ home: _TermsGate
                 │
                 ├─ [yükleniyor]   → CircularProgressIndicator
                 ├─ [şartlar yok]  → TermsOfServiceScreen
                 └─ [kabul edildi] → AuthGate
                         │
                         ├─ [giriş yok]          → LoginScreen
                         ├─ [email doğrulanmamış] → EmailVerificationScreen
                         ├─ [onboarding eksik]    → InterestsOnboardingPage
                         └─ [tam kullanıcı]       → MainShell
                                 │
                                 ├─ Tab 0: HomePage (Feed)
                                 ├─ Tab 1: SearchPage
                                 ├─ Tab 2: ReelsPage
                                 ├─ Tab 3: ActivityPage (Bildirimler)
                                 └─ Tab 4: ProfilePage
```

Bu sıralama **policy-before-product** prensibini uygular: şartlar/doğrulama/onboarding tamamlanmadan ürün özelliklerine erişilemez.

---

## 5) Katman Bazlı Mimari İnceleme

### 5.1 Sunum Katmanı (UI)

#### `features/` — Feature-First Modüller

Modern Flutter mimarisini hedefleyen **feature-first** (özellik odaklı) yapı. Her modül kendi `presentation/pages/` ve `presentation/widgets/` dizinlerine sahip.

| Modül | Sayfa sayısı | Widget sayısı | Durum |
|-------|-------------|---------------|-------|
| `feed` | 2 | 5 | ✅ Aktif |
| `profile` | 6 + 7 (settings) | 1 | ✅ Aktif |
| `dm` | 2 | — | ✅ Aktif |
| `reels` | 1 | — | ✅ Aktif |
| `search` | 2 | — | ✅ Aktif |
| `activity` | 1 | — | ✅ Aktif |
| `onboarding` | 1 | — | ✅ Aktif |
| `auth` | — | — | ⚠️ Placeholder (boş) |

#### `screens/` — Karma Katman

`auth` ekranları buradan aktif olarak çalışmaktadır. `home/` klasörü ise artık kullanılmıyor (legacy). Bu durum **auth domain'inin iki ayrı konumda** (.screens/auth ve features/auth) yaşaması anlamına gelir.

> **Tenkik:** `features/auth` placeholder olduğu sürece "hangi dosya gerçek?" sorusu yanıtsız kalır ve yeni geliştiriciler kaybolur.

---

### 5.2 Veri ve Domain Katmanı

#### `database_service.dart` — God Service Analizi

Bu tek dosya, aşağıdaki tüm domain'leri kapsar:

| Domain | Temsil edilen işlemler |
|--------|----------------------|
| Kullanıcı profili | Okuma, yazma, presence (online/offline), onboarding |
| Story | Oluşturma, silme, görüntülenme takibi |
| Post | Oluşturma, silme, caption, hashtag/mention işleme |
| Feed | Feed üretimi, ranking, cold start, sayfalama |
| Sosyal grafik | Follow/unfollow, sayaç senkronizasyonu |
| Etkileşim | Like, comment, save |
| Block | Engel ekleme/kaldırma/listeleme |
| DM | Thread oluşturma, mesaj gönderme/okuma |
| Bildirim | Üretim, okunma, sayaç |
| Sinyal | `user_post_signals`, `user_feed_events` toplama |

> **Sonuç:** 3 073 satır, 10 domain → Klasik **God Object** anti-pattern.
> Unit test yazımı zorlaşır, bir değişikliğin yan etkisi öngörülemez.

---

### 5.3 Veri Modelleri

#### `UserModel`
```
uid, username, email, displayName, bio, photoUrl
followers, following, postCount
isOnline, lastActiveAt
onboardingInterests: List<String>   ← feed cold start için
onboardingCompletedAt: DateTime?    ← auth_gate kontrol noktası
role: UserRole (user/admin/developer)
isVerified: bool                    ← mavi tik
requiresEmailVerification: bool     ← auth_gate kontrol noktası
```

#### `PostModel`
```
postId, userId, authorUsername, authorPhotoUrl
caption, hashtags, taggedUserIds
likes, commentCount
mediaType: 'image' | 'video'
imageUrl, imageFullUrl, imageThumbUrl   ← üç çözünürlük
processingStatus: 'processing' | 'ready' | 'failed'
playbackType: 'none' | 'hls' | 'mp4'
playbackUrl, variants: {360p, 480p, 720p → URL}
thumbnailUrl, posterUrl
createdAt, updatedAt
```

> `PostModel` video transcoding pipeline'ı ile tam entegre; `processingStatus` ve `variants` alanları Cloud Function sonuçlarını taşır.

#### `DmThreadModel` + `DmMessageModel`
- Thread: katılımcı listesi, son mesaj önizleme, okunmamış sayaç
- Message: metin, zaman damgası, gönderen uid

---

### 5.4 Altyapı Servisleri

#### `auth_service.dart`
- Kayıt: Firebase Auth oluşturma + Firestore `users/` belgesi başlatma
- Giriş/çıkış, şifre sıfırlama
- Admin e-posta listesi (hardcoded → iyileştirme noktası)

#### `storage_service.dart`
- Profil fotoğrafı yükleme
- Post görseli yükleme (full + thumb variant)
- Story medya yükleme
- Video thumbnail yükleme, poster görseli

#### `notification_service.dart`
- FCM token yaşam döngüsü (kayıt, güncelleme, silme)
- Foreground mesajları → `flutter_local_notifications` kanalına aktarma
- Payload parse → sayfa yönlendirme: DM → `dm_chat_page`, profil → `user_profile_page`, gönderi → `post_detail_page`, aktivite → `activity_page`

#### `admin_service.dart`
- Kullanıcı listeleme ve arama
- Kullanıcı doğrulama (isVerified yazma)
- Kullanıcı silme
- Platform istatistikleri (toplam kullanıcı, gönderi, aktif kullanıcı)
- Kasıtlı olarak devre dışı bırakılmış: rol değiştirme metodu

---

### 5.5 State Management (Provider)

| Provider | Sorumluluk | Kalıcılık |
|----------|-----------|-----------|
| `ThemeProvider` | `ThemeMode` (light/dark), `toggleTheme()` / `setTheme()` | SharedPreferences |
| `LanguageProvider` | `Locale` (tr/en) | SharedPreferences |
| `TermsProvider` | `accepted: bool`, `accept()` | SharedPreferences |

Tüm provider'lar `ChangeNotifier` mixin'i kullanır. `Consumer` / `Consumer2` ile widget'lar yeniden oluşturulur.

---

### 5.6 Tema Sistemi

```
AppColors (core/constants/app_colors.dart)
   ├─ Marka: accent=#18E0FF (cyan), accentPurple, accentPink, accentOrange
   ├─ Tehlike: danger=#FF4D67
   ├─ Light: background=#F9FAFF, surface, textPrimary, border
   ├─ Dark: darkBackground=#0B0D12, darkSurface, darkTextPrimary
   └─ Glass efekt: glassDark, glassStroke

core/theme/
   ├─ light_theme.dart         ← ThemeData.light() özelleştirmesi
   ├─ dark_theme.dart          ← ThemeData.dark() özelleştirmesi
   ├─ high_contrast_theme.dart ← Erişilebilirlik (a11y) teması
   └─ app_theme.dart           ← AppTheme.light / AppTheme.dark fabrika erişimi

ThemeProvider → MaterialApp.themeMode → otomatik tema geçişi
```

---

### 5.7 Çoklu Dil (i18n)

- `l10n/` dizininde ARB format dosyaları
- `flutter_localizations` paketi: `GlobalMaterialLocalizations`, `GlobalWidgetsLocalizations`, `GlobalCupertinoLocalizations`
- `LanguageProvider` ile kullanıcı tercihine göre `Locale('tr')` / `Locale('en')` değişimi

---

## 6) Bağımlılık Analizi (pubspec.yaml)

### Üretim Bağımlılıkları

| Paket | Versiyon | Kullanım |
|-------|----------|----------|
| `firebase_core` | ^3.8.0 | Firebase başlatma |
| `firebase_auth` | ^5.3.3 | Kimlik doğrulama |
| `cloud_firestore` | ^5.5.0 | Gerçek zamanlı veritabanı |
| `firebase_storage` | ^12.3.6 | Medya dosyası depolama |
| `firebase_messaging` | ^15.1.5 | Push bildirim |
| `provider` | ^6.1.2 | State management |
| `shared_preferences` | ^2.3.3 | Yerel tercih depolama |
| `cached_network_image` | ^3.4.1 | Ağ görseli önbelleği |
| `image_picker` | ^1.1.2 | Galeriden / kameradan medya seçimi |
| `image_cropper` | ^9.1.0 | Görsel kırpma |
| `image` | ^4.5.4 | Görsel işleme |
| `video_player` | ^2.9.2 | Video oynatma |
| `video_thumbnail` | ^0.5.6 | Video kapak görseli üretme |
| `share_plus` | ^10.1.2 | Native paylaşım |
| `intl` | ^0.20.1 | Tarih/saat yerelleştirme |
| `uuid` | ^4.5.1 | Benzersiz ID üretimi |
| `path` | ^1.9.1 | Dosya yolu yardımcıları |
| `flutter_local_notifications` | ^18.0.1 | Cihaz içi bildirim |

### Geliştirici Bağımlılıkları

| Paket | Kullanım |
|-------|----------|
| `flutter_lints` | Kod kalite kuralları |
| `flutter_launcher_icons` | Uygulama ikonu oluşturma |

---

## 7) Backend: Cloud Functions (`functions/index.js` — 656 satır)

| Fonksiyon | Tetikleyici | Açıklama |
|-----------|-------------|----------|
| `cleanupExpiredStories` | Scheduled (zamanlanmış) | Süresi dolmuş story belgelerini ve Storage dosyalarını siler |
| `sendDmPushNotification` | Firestore `onCreate` (DM mesajı) | Alıcının FCM tokenına push bildirim gönderir |
| `sendSocialPushNotification` | Firestore `onCreate` (bildirim belgesi) | Like, comment, follow bildirimlerini push'a çevirir |
| `startVideoTranscoding` | Storage `onFinalize` (video yükleme) | Video transcoding başlatır; Firestore'da `processingStatus=processing` yazar |
| `finalizeVideoProcessing` | Scheduled veya transcoding callback | Çıktı URL'lerini (HLS, MP4, variants) Firestore'a yazar, `processingStatus=ready` |

---

## 8) Güvenlik Analizi

### 8.1 Firestore Kuralları (`firestore.rules` — 193 satır)

#### Yardımcı Fonksiyonlar

```javascript
isAuth()               // request.auth != null
isOwner(uid)           // giriş yapanın uid'si eşleşiyor mu?
getUserRole()          // users/{uid}.role alanını okur
isAdmin()              // role in ['admin', 'developer']
isCounterOnlyUserUpdate() // yalnızca followers/following sayaçlarına +1/-1 değişim izni
```

#### Koleksiyon Bazlı Kurallar

| Koleksiyon | Okuma | Yazma |
|-----------|-------|-------|
| `users` | ⚠️ Herkese açık (`if true`) | Sahibi veya admin |
| `posts` | Giriş yapan herkes | Sahibi veya admin |
| `likes` | Giriş yapan herkes | Sahibi (oluşturma/silme) |
| `comments` | Giriş yapan herkes | Sahibi (oluşturma/silme) |
| `saves` | Sahibi | Sahibi |
| `follows` | Giriş yapan herkes | Sahibi |
| `blocks` | Sahibi | Sahibi |
| `notifications` | Sahibi | Admin veya sistem |
| `dm_threads` | Katılımcı | Katılımcı |
| `dm_threads/messages` | Katılımcı | Katılımcı |

#### Güvenlik Güçlü Yönler
- `isCounterOnlyUserUpdate()` ile takip/takipten çıkma işlemlerinde sayaç manipülasyonu +1/-1 ile sınırlı.
- DM erişimi katılımcı bazlı; üçüncü taraflar okuyamaz.
- Save koleksiyonu yalnızca sahibi okuyabilir; başkasının kayıt listesi gizli.

#### Güvenlik İyileştirme Noktaları
- `users` için `allow read: if true` → çözüm: genel alanları (username, photoUrl) herkese, hassas alanları (email, onboardingInterests) yalnızca sahibine açık yapan **belge bazlı ayrıştırma** veya **alan maskeleme**.
- `posts` `create/update` kurallarında allowed keys ve değer tipi doğrulaması eklenebilir.

### 8.2 Storage Kuralları (`storage.rules` — 50 satır)

- Owner-based write: yalnızca sahibi kendi dosyasına yazabilir.
- MIME tipi doğrulaması: görsel ve video formatlarıyla sınırlı.
- Dosya boyutu limitleri tanımlı.
- İyileştirme: dosya adı/desen doğrulama ve kötüye kullanım kısıtlamaları.

---

## 9) Çalışma Zamanı Kritik Akışları

### 9.1 Video Post Oluşturma ve İşleme

```
[Kullanıcı video seçer]
      │
[create_post_page.dart]
      │ video_thumbnail → kapak görseli üretir
      │ storage_service.dart → Storage'a video yükler
      │ database_service.dart → posts/{id} yazar
      │   processingStatus = 'processing'
      ▼
[Cloud Function: startVideoTranscoding]
      │ Video işleme (HLS segmentleri, MP4 variants)
      ▼
[Cloud Function: finalizeVideoProcessing]
      │ posts/{id} güncellenir:
      │   processingStatus = 'ready'
      │   playbackType = 'hls' | 'mp4'
      │   playbackUrl = ...
      │   variants = {360p, 480p, 720p}
      ▼
[network_video_player.dart]  ← Firestore stream ile anlık güncellemeyi yakalar
      │ playbackType'a göre HLS veya MP4 oynatır
```

### 9.2 DM Mesaj + Push Bildirimi

```
[dm_chat_page.dart]
      │ database_service.dart → dm_threads/{id}/messages yazar
      ▼
[Cloud Function: sendDmPushNotification]
      │ Alıcının FCM tokeni okunur
      │ FCM Admin SDK ile push gönderilir
      ▼
[Alıcı cihaz]
      │ notification_service.dart → payload parse
      │   type = 'dm' → appNavigatorKey ile dm_chat_page'e yönlendir
```

### 9.3 Feed Üretimi ve Sıralama

```
database_service.getFeedPosts()
      │
      ├─ [takip edilen var] → takip edilen kullanıcı postları
      │       │ rankPostsForUser() → sinyal skoru ile sıralama
      │       │   user_post_signals (like/comment/save geçmişi)
      │       │   user_feed_events (görüntülenme süresi)
      │
      └─ [takip yok / az içerik] → _buildColdStartFeed()
              │ onboardingInterests → ilgili hashtag postları
              │ trend postlar → fallback
```

### 9.4 Auth + Onboarding Politika Zinciri

```
auth_gate.dart:
  Firebase.authStateChanges() stream
      │
      ├─ requiresEmailVerification=true AND !emailVerified
      │       → EmailVerificationScreen (bekletme + yeniden gönder)
      │
      ├─ onboardingCompletedAt == null
      │       → InterestsOnboardingPage
      │         (seçilen ilgiler → database_service.completeUserOnboarding())
      │
      └─ Tüm koşullar geçildi → MainShell
```

---

## 10) Teknik Borç ve Risk Matrisi

| Risk | Etki | Olasılık | Öncelik | Gerekçe |
|------|------|----------|---------|---------|
| `database_service` 3 073 satır, 10 domain | Çok Yüksek | Kesin | **P1** | God Service — bakım ve test imkânsız |
| `features/auth` placeholder; `screens/auth` aktif | Orta | Kesin | **P1** | Çift kaynak karışıklığı |
| Test kapsamı sıfıra yakın | Yüksek | Kesin | **P1** | Regresyon yakalanmaz |
| `users` koleksiyonu herkese açık okuma | Orta | Etkin | **P2** | Tüm profil alanları açık |
| Admin e-posta listesi hardcoded | Düşük-Orta | Kesin | **P2** | Kod değişikliği olmadan yönetilemiyor |
| Counter yarış durumları (yüksek trafik) | Orta | Olası | **P2** | Firestore transaction yok, counter hotspot |
| Legacy `screens/home/` dizini | Düşük | Kesin | **P3** | Bakım yükü / bilişsel kalabalık |

---

## 11) İyileştirme Yol Haritası

### Faz 1 — Mimari Netleştirme (1-2 hafta)
**Hedef:** Mevcut davranışı bozmadan yapıyı netleştirmek.

1. `features/auth/presentation/` altına aktif auth ekranlarını taşı; `screens/auth/` dizinini sil.
2. `database_service.dart` için kamu API envanteri çıkar (hangi methodlar dışarıdan kullanılıyor?).
3. `screens/home/` legacy dizinini temizle.

**Çıkış kriteri:** "Bu özellik hangi klasörde?" sorusuna tek cevap verilebilmeli.

### Faz 2 — Servis Ayrıştırma (2-4 hafta)
**Hedef:** God service'i bounded context servislerine bölmek.

| Önerilen Yeni Servis | Sorumluluk |
|---------------------|-----------|
| `user_service.dart` | Profil CRUD, presence, onboarding |
| `post_service.dart` | Post oluşturma/silme, caption/hashtag |
| `feed_service.dart` | Feed üretimi, ranking, cold start |
| `social_graph_service.dart` | Follow/unfollow, block, sayaç |
| `dm_service.dart` | DM thread ve mesaj işlemleri |
| `notification_data_service.dart` | Bildirim üretimi ve okunma |

**Çıkış kriteri:** Her servis tek domain; method sayısı servis başına ≤ 20.

### Faz 3 — Test ve Güvenlik Sertleştirme (2 hafta)
**Hedef:** Üretime yakın kalite güvencesi.

**Test Kapsamı:**
- Signup → email doğrulama → onboarding → feed akışı (integration test)
- Like / comment / follow işlemleri (birim test)
- DM gönder → bildirim tetikleme (integration test)

**Güvenlik:**
- `users` profil okuma için alan bazlı ayrıştırma
- Firestore kuralları için emulator tabanlı otomasyon testleri
- Admin e-posta listesini Firestore config belgesiyle yönet

**Çıkış kriteri:** Kritik akış regresyonları otomatik yakalanır.

---

## 12) Sık Sorulan Sorular — Detaylı Teknik Cevaplar

---

### S1: "Neden Terms ekranı açılıyor?"

**Sorumlu dosyalar:** `lib/app.dart` → `_TermsGate` · `lib/providers/terms_provider.dart` · `lib/screens/terms/terms_of_service_screen.dart`

**Nasıl çalışır:**

`TermsProvider`, uygulama ayağa kalkarken `SharedPreferences`'dan `terms_accepted` (bool) ve `terms_version` (int) anahtarlarını okur.

```dart
// terms_provider.dart
static const int currentTermsVersion = 1;
// Kaydedilen sürüm güncel sürümle eşleşmiyorsa kabul edilmemiş sayılır
_accepted = (prefs.getBool(_termsKey) ?? false)
         && savedVersion >= currentTermsVersion;
```

`_TermsGate` bu durumu izler:

```dart
// app.dart — _TermsGate.build()
if (!terms.initialized)  → CircularProgressIndicator  // SharedPrefs henüz yüklenmedi
if (!terms.accepted)     → TermsOfServiceScreen        // Kabul yoksa şartlar ekranı
else                     → AuthGate                    // Kabul varsa devam
```

Kullanıcı "Kabul Et" butonuna basınca `TermsProvider.accept()` hem `_accepted = true` yapar hem de `SharedPreferences`'a kaydeder. Bir sonraki açılışta doğrudan `AuthGate`'e geçilir.

**Versiyon mekanizması:** `currentTermsVersion` değeri artırılırsa tüm kullanıcılar şartları yeniden kabul etmek zorunda kalır.

---

### S2: "Onboarding'e neden düşüyor?"

**Sorumlu dosyalar:** `lib/core/auth/auth_gate.dart` · `lib/features/onboarding/presentation/pages/interests_onboarding_page.dart` · `lib/services/database_service.dart` → `completeUserOnboarding`

**Nasıl çalışır:**

`AuthGate`, giriş yapan kullanıcının Firestore belgesini `StreamBuilder` ile dinler ve iki kademeli kontrol uygular:

```dart
// auth_gate.dart
final mustVerifyEmail = user?.requiresEmailVerification ?? false;
final isEmailVerified  = snapshot.data!.emailVerified;

if (mustVerifyEmail && !isEmailVerified)
  → EmailVerificationScreen   // 1. kademe: e-posta onayı

final onboardingCompleted = user?.onboardingCompletedAt != null;
if (!onboardingCompleted)
  → InterestsOnboardingPage   // 2. kademe: ilgi seçimi
```

`onboardingCompletedAt` alanı `UserModel`'de `DateTime?` tipindedir; `null` ise onboarding tamamlanmamış demektir.

Kullanıcı ilgi alanı seçimi yaptığında `database_service.completeUserOnboarding()` çağrılır; bu metod `onboardingCompletedAt` alanına `FieldValue.serverTimestamp()` yazar. Stream güncellenir, `AuthGate` yeniden build olur ve `MainShell`'e geçilir.

---

### S3: "Email doğrulama zorunluluğu nerede?"

**Sorumlu dosyalar:** `lib/services/auth_service.dart` · `lib/screens/auth/email_verification_screen.dart` · `lib/core/auth/auth_gate.dart`

**Nasıl çalışır:**

`AuthService.signUp()` başarıyla tamamlandıktan sonra Firebase'e doğrulama e-postası gönderir:

```dart
// auth_service.dart
await _auth.createUserWithEmailAndPassword(email: email, password: password);
// Firestore kullanıcı belgesi oluşturuluyor...
await userCredential.user!.sendEmailVerification();   // ← e-posta gönderildi
```

`AuthGate`, `user.requiresEmailVerification` ve `snapshot.data!.emailVerified` alanlarına bakar. Doğrulama yapılmamışsa `EmailVerificationScreen` gösterilir. Bu ekran kullanıcıya yeniden gönderme seçeneği sunar ve Firebase'in `emailVerified` durumunu poll eder; doğrulandığı anda `AuthGate` stream'i güncellenir ve geçilir.

---

### S4: "Feed nasıl hesaplanıyor ve sıralanıyor?"

**Sorumlu dosyalar:** `lib/services/database_service.dart` → `getFeedPosts`, `rankPostsForUser`, `_buildColdStartFeed`, `_scorePostForUser`

**Nasıl çalışır — üç katmanlı sistem:**

#### Katman 1: Takip Edilen Kullanıcıların Postları

```dart
// database_service.dart — getFeedPosts()
// follows koleksiyonundan takip edilen uid'ler çekilir
// engellenen kullanıcılar filtrelenir
// posts koleksiyonunda whereIn ile batch sorgu yapılır (max 10 uid/sorgu)
// createdAt DESC ile sıralanır
```

#### Katman 2: Soğuk Başlangıç (İlk 24 saat)

Yeni kayıtlı kullanıcılarda takip edilen yok veya az olur. Bu durumda `_buildColdStartFeed` devreye girer:

```dart
// _buildColdStartFeed()
// %70 → onboardingInterests'e uyan hashtag postları
// %30 → trend postlar (son 7 gün, beğeni sayısına göre)
// Fallback: takip postlarından dolduruluyor
// Son adım: rankPostsForUser() ile puanlama yapılır
```

#### Katman 3: Sıralama Algoritması (`rankPostsForUser`)

```dart
// Her post için _scorePostForUser() puanı hesaplanır:
// - Takip edilen biri mi? → puan artışı
// - Post'un hashtag'leri kullanıcının ilgi alanlarıyla örtüşüyor mu? → puan artışı
// - Kullanıcının video affinitesi yüksek ve bu bir video mu? → puan artışı
// - Ne kadar yeni? → zamansal bozunma (decay) uygulanır
// - Gizlenen postlar filtrelenir
// Aynı kullanıcıdan max 2 post ilk 20'ye girer (author diversity)
```

Sonuç: kişiselleştirilmiş, çeşitli ve güncel bir feed.

---

### S5: "Story halkaları nasıl görünüyor?"

**Sorumlu dosyalar:** `lib/shared/widgets/story_aware_avatar.dart` · `lib/features/feed/presentation/widgets/story_bubble.dart`

**Nasıl çalışır:**

`StoryAwareAvatar`, kullanıcının aktif story'si olup olmadığını Firestore'dan kontrol eder. Story varsa avatar çevresinde renkli halka gösterir (Instagram tarzı), yoksa düz avatar dairesi çizilir. Halka rengi marka gradyanı (`AppColors.accent` → `AppColors.accentPink`) uygular.

`StoryBubble`, ana feed'in üst kısmındaki story bar'da kullanılır; küçük daire avatar + kullanıcı adı kombinasyonu ile gösterilir.

---

### S6: "Video oynatma nereden yönetiliyor?"

**Sorumlu dosyalar:** `lib/shared/widgets/network_video_player.dart` · `lib/shared/widgets/video_cover_image.dart`

**Nasıl çalışır:**

`PostModel.playbackType` alanı Cloud Function tarafından doldurulur: `'hls'`, `'mp4'` veya `'none'`.

```
processingStatus = 'processing' → VideoCoverImage gösterilir (kapak + yükleniyor ikonu)
processingStatus = 'ready'      → NetworkVideoPlayer devreye girer
  playbackType = 'hls'  → HLS stream URL ile VideoPlayerController.networkUrl()
  playbackType = 'mp4'  → Doğrudan MP4 URL ile oynatma
  variants alanı        → 360p / 480p / 720p seçenekleri
```

`NetworkVideoPlayer`, Firestore stream'i ile `processingStatus` değişimini anlık dinler; transcode tamamlandığı anda `VideoCoverImage` kaldırılır ve video oynatıcı otomatik başlar.

---

### S7: "DM + push akışı nerede?"

**Sorumlu dosyalar:** `lib/features/dm/presentation/pages/dm_chat_page.dart` · `lib/services/database_service.dart` · `functions/index.js` → `sendDmPushNotification` · `lib/services/notification_service.dart`

**Tam akış:**

```
[dm_chat_page.dart]
  ↓ kullanıcı mesaj gönderir
database_service → dm_threads/{threadId}/messages/{msgId} belgesi Firestore'a yazılır

[Cloud Function: sendDmPushNotification]  ← Firestore onCreate tetikleyici
  ↓ alıcının users/{uid}.fcmToken okunur
  ↓ FCM Admin SDK ile push gönderilir
  ↓ payload: { route: 'dm_chat', threadId, senderId }

[Alıcı cihaz — notification_service.dart]
  _navigateFromPayloadMap(data):
    route == 'dm_chat' && threadId & senderId dolu
      → navigator.push(DmChatPage(threadId, otherUserId))

  Uygulama ön planda ise:
    _handleForegroundMessage() → _localNotifications.show() ile yerel bildirim
    Kullanıcı tıklarsa → _handleLocalNotificationTap() → aynı yönlendirme
```

Uygulama kapalıyken bildirime tıklanınca `getInitialMessage()` ile payload alınır ve aynı yönlendirme çalışır.

---

### S8: "Admin işlemleri nerede?"

**Sorumlu dosyalar:** `lib/screens/admin/admin_panel_screen.dart` · `lib/services/admin_service.dart` · `lib/models/user_model.dart` → `UserRole`

**Nasıl çalışır:**

`MainShell` veya ayarlar ekranı, `UserModel.role` değeri `admin` ya da `developer` ise admin paneline giriş sunar. `AdminService` aşağıdaki işlemleri sağlar:

| Metod | İşlev |
|-------|-------|
| `getUsers()` | Tüm kullanıcı listesi + arama |
| `verifyUser(uid)` | `isVerified = true` → mavi tik |
| `deleteUser(uid)` | Kullanıcı Firestore belgesini siler |
| `getPlatformStats()` | Toplam kullanıcı, gönderi, aktif kullanıcı |

Rol değiştirme metodu kasıtlı olarak devre dışı bırakılmıştır (yetki yükseltme kötüye kullanım riski).

Admin kimliği iki kanaldan belirlenir:
1. `AuthService._adminEmails` listesi → kayıt sırasında `role = 'developer'` atanır.
2. `firestore.rules` → `isAdmin()` helper: `getUserRole() in ['admin', 'developer']`.

---

### S9: "Tema nasıl değiştiriliyor?"

**Sorumlu dosyalar:** `lib/providers/theme_provider.dart` · `lib/core/theme/app_theme.dart` · `lib/widgets/theme_toggle_button.dart`

**Nasıl çalışır:**

```dart
// theme_provider.dart
ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

Future<void> toggleTheme() async {
  _isDarkMode = !_isDarkMode;
  notifyListeners();
  prefs.setBool('theme_mode', _isDarkMode);  // SharedPrefs'e kaydedilir
}
```

`App` widget'ı `ThemeProvider`'ı `Consumer2` ile dinler:

```dart
// app.dart
MaterialApp(
  theme:     AppTheme.light,   // core/theme/light_theme.dart
  darkTheme: AppTheme.dark,    // core/theme/dark_theme.dart
  themeMode: themeProvider.themeMode,  // Provider'dan gelen değer
)
```

`ThemeToggleButton` widget'ı `Provider.of<ThemeProvider>` ile `toggleTheme()` çağırır. Uygulama yeniden başlatıldığında SharedPrefs'ten yüklenen `_isDarkMode` son tercih korunur.

`AppColors` sınıfı hem light hem dark varyantları için sabit renk değerleri tanımlar (örn. `darkBackground = Color(0xFF0B0D12)`).

---

### S10: "Dil nasıl değiştiriliyor?"

**Sorumlu dosyalar:** `lib/providers/language_provider.dart` · `lib/app.dart`

**Nasıl çalışır:**

```dart
// language_provider.dart
static const String _langKey = 'app_language';

Future<void> setLanguage(String code) async {
  if (code != 'tr' && code != 'en') return;  // yalnızca iki dil
  _languageCode = code;
  notifyListeners();
  prefs.setString(_langKey, code);  // kalıcı kayıt
}
```

`MaterialApp.locale` her zaman `languageProvider.locale` değerini alır. `Consumer2<ThemeProvider, LanguageProvider>` ile `setLanguage('en')` çağrıldığı anda uygulama dili anında değişir, sayfa yeniden yüklenmesine gerek yoktur.

---

### S11: "Engelleme/gizlilik mantığı nerede?"

**Sorumlu dosyalar:** `lib/features/profile/presentation/pages/settings/blocked_users_page.dart` · `lib/services/database_service.dart` → `blockUser`, `unblockUser`, `_getBlockedUserIdsOnce`, `_isBlockedBetween`

**Nasıl çalışır:**

Engelleme verisi Firestore'daki `blocks` koleksiyonunda tutulur. `_getBlockedUserIdsOnce()` bir kullanıcının engellediği uid listesini cache'ler. Bu liste feed, profil ve DM akışlarının başında filtre olarak uygulanır:

```dart
// getFeedPosts() içinde:
final blockedIds = await _getBlockedUserIdsOnce(userId);
final followedUserIds = followsSnapshot.docs
    .where((id) => !blockedIds.contains(id))  // ← engellenenler çıkarılır
    .toList();

// getUserPosts() içinde:
if (await _isBlockedBetween(currentUserId, userId))
  return <PostModel>[];  // ← karşılıklı engel varsa postlar gizlenir
```

Firestore kurallarında `blocks` koleksiyonu yalnızca sahibine okuma ve yazma izni verir; başka hiçbir kullanıcı kimin kimi engellediğini göremez.

---

### S12: "Rol sistemi nasıl çalışıyor?"

**Sorumlu dosyalar:** `lib/models/user_model.dart` → `UserRole` · `lib/services/auth_service.dart` → `_adminEmails` · `firestore.rules` → `isAdmin()`

**Nasıl çalışır — iki katmanlı sistem:**

**Katman 1: Kayıt sırasında rol ataması (istemci tarafı)**

```dart
// auth_service.dart
static const List<String> _adminEmails = [
  'bilalizzettin05@gmail.com',
];

// _createUserDocument() içinde:
final bool isAdminUser = isAdminEmail(email);
await userRef.set({
  'role': isAdminUser ? 'developer' : 'user',
  ...
});
```

**Katman 2: Firestore güvenlik kuralları (sunucu tarafı)**

```javascript
// firestore.rules
function getUserRole() {
  return get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role;
}

function isAdmin() {
  return isAuth() && getUserRole() in ['admin', 'developer'];
}
```

`isAdmin()` her hassas yazma işleminde (kullanıcı silme, isVerified güncelleme, içerik moderasyonu) Firestore kurallarında çağrılır. Yani istemci tarafı `role` alanı değiştirilse bile sunucu kuralı yetkisiz işlemi reddeder.

**UserRole enum:**

```dart
// user_model.dart
enum UserRole {
  user,       // Normal kullanıcı — standart özellikler
  admin,      // Yönetici — içerik moderasyonu + kullanıcı yönetimi
  developer   // Geliştirici — admin tüm yetkiler + geliştirme araçları
}
```

---

## 13) Sunum İçin Hazır Çerçeve

### Slayt 1 — Proje Amacı
Showstagram: sosyal medya çekirdeğinin (feed, DM, reels, story, bildirim) Flutter + Firebase ile uçtan uca uygulanması.

### Slayt 2 — Teknoloji Yığını
Flutter 3 · Firebase (Auth, Firestore, Storage, Messaging, Functions) · Provider · Cloud Functions (Node.js)

### Slayt 3 — Açılış Akış Şeması
`main()` → `_TermsGate` → `AuthGate` → email doğrulama → onboarding → `MainShell`

### Slayt 4 — Tam Modül Haritası
`core` (altyapı) · `features` (8 modül) · `screens` (auth aktif, legacy) · `services` (5 servis) · `models` (4 model) · `providers` (3 provider) · `shared/widgets` (10 widget)

### Slayt 5 — Ölçülebilir Kod Gerçekleri
73 Dart dosyası · 3 073 satır `database_service` · 656 satır Cloud Functions · 193 satır Firestore kuralı

### Slayt 6 — Video İşleme Pipeline
Upload → `startVideoTranscoding` → HLS/MP4 + variants → `finalizeVideoProcessing` → `processingStatus=ready` → oynatıcı güncellenir

### Slayt 7 — Güçlü Tasarım Kararları
Policy-before-product kapısı · push payload yönlendirmesi · sinyal-tabanlı feed ranking · cold start onboarding

### Slayt 8 — Mimari Tenkik (Dürüst Değerlendirme)
God service (P1) · çift auth katmanı (P1) · test boşluğu (P1) · profil okuma açıklığı (P2)

### Slayt 9 — Güvenlik Mimarisi
`isAuth()` / `isOwner()` / `isAdmin()` helper'lar · `isCounterOnlyUserUpdate()` ince kontrol · MIME + boyut sınırları · DM katılımcı izolasyonu

### Slayt 10 — Refactor Yol Haritası
Faz 1 (katman netleştirme) → Faz 2 (6 bounded context servis) → Faz 3 (test + güvenlik sertleştirme)

### Slayt 11 — Beklenen Kazanımlar
Bakım kolaylığı · hızlanan geliştirme · düşen regresyon riski · üretime açılabilir güvenlik seviyesi

### Slayt 12 — Sonuç
Proje fonksiyonel olarak güçlü bir MVP sunuyor. Sürdürülebilirlik için servis ayrıştırma ve test yatırımı kritik; doğru refactor planıyla ders projesi seviyesinden yarı-üretim kalitesine çıkarılabilir.

---

## 14) Nihai Değerlendirme

Showstagram, kapsamı ve teknik bütünlüğü açısından bir ders/MVP projesi için üst düzey bir çalışmadır. Firebase entegrasyonu gerçek zamanlı, video pipeline uçtan uca, güvenlik kuralları iskelet olarak sağlam kurulmuştur.

Öncelikli geliştirme yatırımı `database_service.dart` dosyasının domain'lere ayrıştırılmasına yapılmalıdır. Bu tek adım, bakım maliyetini dramatik biçimde düşürür, test yazmayı mümkün kılar ve özellik geliştirme hızını artırır.

---

> **Not:** Bu rapor aktif kaynak kodunun doğrudan incelenmesine dayanmaktadır. Refactor sonrası 5, 9 ve 12. bölümlerin güncellenmesi önerilir.

