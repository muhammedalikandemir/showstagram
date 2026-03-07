<div align="center">

<!-- LOGO -->
<img src="insta_project/assets/icon/app_icon.png" alt="App Logo" width="120" height="120" style="border-radius: 24px;" />

# 📱 Showstagram — Sosyal Medya Uygulaması

**Flutter & Firebase ile geliştirilmiş, tam özellikli mobil sosyal medya platformu.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)](https://firebase.google.com)
[![Dart](https://img.shields.io/badge/Dart-3.11-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

</div>

---
## 📸 Ekran Görüntüleri

<div align="center">

### Kayıt Ekranı ve Giriş Yapma Ekranı

<img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/signup.jpg" width="250" alt="Kayıt" /> | <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/login.jpg" width="250" alt="Kayıt" />

---

### Ana Akış (Feed)

<img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/feed.jpg" width="250" alt="Ana Sayfa" />

---

### Keşfet & Arama

<img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/feed.jpg" width="250" alt="Keşfet" />

---
## Reels

<img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/reels.gif" width="250" alt="Reels"/>

---
### Profil, Profil Düzenleme & Ayarlar

| Profil | Profil Düzenleme | Ayarlar |
|:---:|:---:|:---:|
| <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/login.jpg" width="220" alt="Profil" /> | <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/profile_edit.jpg" width="220" alt="Profil Düzenleme" /> | <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/options.jpg" width="220" alt="Ayarlar" /> |

---

### Mesajlar & Bildirimler

| DM Gelen Kutusu | Bildirimler |
|:---:|:---:|
| <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/dm.jpg" width="220" alt="Mesajlar" /> | <img src="https://github.com/B23i/YZL321-mobil-app-project/blob/main/insta_project/assets/screenshots/notification.jpg" width="220" alt="Bildirimler" /> |

</div>

---

## 🚀 Özellikler

<details>
<summary><b>📰 Ana Akış (Feed)</b></summary>

- Takip edilen kullanıcıların gönderileri
- Hikaye baloncukları (Stories)
- Gönderi beğenme, yorum yapma ve kaydetme
- Mention (`@kullanıcı`) ve hashtag (`#etiket`) desteği
- İzlenim (impression) takibi
- Gönderi detay sayfası

</details>

<details>
<summary><b>🎬 Reels (Kısa Video)</b></summary>

- TikTok tarzı dikey kaydırmalı video akışı
- Lazy loading ile sayfalandırmalı yükleme
- Mute/unmute, beğeni, kaydetme, yorum
- Çoklu çözünürlük desteği (360p / 480p / 720p)
- Video izleme süresi takibi

</details>

<details>
<summary><b>👤 Profil</b></summary>

- Kişisel ve başkasına ait profil sayfaları
- Gönderi / Reels sekme görünümü
- Hikaye yükleme ve görüntüleme
- Takip etme / takipten çıkma
- Takipçi ve takip listesi
- Profil düzenleme
- Gönderi oluşturma
- Beğenilen, kaydedilen ve yorumlanan gönderiler

</details>

<details>
<summary><b>🔍 Arama & Keşfet</b></summary>

- Kullanıcı ve gönderi arama
- Keşfet ızgarası (explore grid) — pagination ile
- Hashtag sayfası

</details>

<details>
<summary><b>💬 Direkt Mesajlar (DM)</b></summary>

- DM gelen kutusu
- Bire bir sohbet ekranı
- Okunmamış mesaj göstergesi
- Yeni sohbet başlatma

</details>

<details>
<summary><b>🔔 Aktivite & Bildirimler</b></summary>

- Beğeni, takip, yorum ve mention bildirimleri
- Firebase Cloud Messaging (FCM) push bildirimleri
- Yerel bildirim desteği

</details>

<details>
<summary><b>🔐 Kimlik Doğrulama</b></summary>

- Email / Şifre ile kayıt ve giriş
- Email doğrulama
- Şifre sıfırlama
- Kullanım şartları onay akışı
- İlgi alanı seçimi (onboarding)

</details>

<details>
<summary><b>🛠️ Admin Paneli</b></summary>

- Kullanıcı ve içerik yönetimi
- Raporlanan içerik moderasyonu

</details>

---

## 🛠️ Kullanılan Teknolojiler

### Backend & Altyapı

| Teknoloji | Açıklama |
|---|---|
| **Firebase Auth** | Kullanıcı kimlik doğrulama |
| **Cloud Firestore** | NoSQL veritabanı |
| **Firebase Storage** | Medya dosyaları depolama |
| **Firebase Messaging** | Push bildirimleri (FCM) |
| **Firebase Functions** | Sunucu taraflı cloud fonksiyonlar |

### Flutter Paketleri

| Paket | Versiyon | Kullanım |
|---|---|---|
| `provider` | ^6.1.2 | State management |
| `cached_network_image` | ^3.4.1 | Optimize görüntü yükleme |
| `image_picker` | ^1.1.2 | Galeri/kamera medya seçimi |
| `image_cropper` | ^9.1.0 | Görsel kırpma |
| `video_player` | ^2.9.2 | Video oynatma |
| `video_thumbnail` | ^0.5.6 | Video önizleme kareleri |
| `flutter_local_notifications` | ^18.0.1 | Yerel bildirimler |
| `share_plus` | ^10.1.2 | İçerik paylaşımı |
| `shared_preferences` | ^2.3.3 | Yerel depolama |
| `intl` | ^0.20.1 | Tarih & çoklu dil desteği |
| `auto_size_text` | ^3.0.0 | Otomatik boyutlanan metin |

---

## 🏗️ Proje Mimarisi

Proje **Feature-First Clean Architecture** prensibini benimsemektedir.

```
lib/
├── main.dart                  # Uygulama giriş noktası
├── app.dart                   # MaterialApp, tema & routing
├── firebase_options.dart      # Firebase konfigürasyonu
│
├── features/                  # Feature-based modüller
│   ├── activity/              # Aktivite & bildirimler
│   ├── auth/                  # Kimlik doğrulama
│   ├── dm/                    # Direkt mesajlar
│   ├── feed/                  # Ana akış
│   ├── onboarding/            # İlk kurulum sihirbazı
│   ├── profile/               # Kullanıcı profili
│   ├── reels/                 # Kısa video akışı
│   └── search/                # Arama & keşfet
│
├── screens/                   # Genel ekranlar
│   ├── admin/                 # Admin paneli
│   ├── auth/                  # Auth ekranları
│   ├── home/                  # Ana navigasyon
│   └── terms/                 # Kullanım şartları
│
├── models/                    # Veri modelleri
├── services/                  # İş mantığı servisleri
├── providers/                 # State yönetimi
├── core/                      # Ortak sistem bileşenleri
│   ├── auth/                  # AuthGate
│   ├── constants/             # Renkler, boyutlar, asset'ler
│   ├── theme/                 # Light / Dark / High Contrast temalar
│   └── utils/                 # Responsive yardımcılar
├── shared/widgets/            # Paylaşılan widget'lar
└── l10n/                      # Dil dosyaları (TR & EN)
```

---

## 🌍 Çoklu Dil Desteği

Uygulama **Türkçe** ve **İngilizce** dillerini desteklemektedir. Dil tercihi uygulama içinden değiştirilebilir.

---

## 🎨 Tema Desteği

| Tema | Açıklama |
|---|---|
| ☀️ Light | Açık tema |
| 🌙 Dark | Koyu tema |
| ♿ High Contrast | Yüksek kontrast (erişilebilirlik) |

---

## ⚙️ Kurulum

### Gereksinimler

- Flutter SDK `^3.x`
- Dart SDK `^3.11.0`
- Firebase projesi (Firestore, Auth, Storage, Messaging etkin)
- Android Studio / Xcode

### Adımlar

```bash
# 1. Repoyu klonla
git clone https://github.com/KULLANICI_ADIN/insta_project.git
cd insta_project

# 2. Bağımlılıkları yükle
flutter pub get

# 3. Firebase konfigürasyonunu ekle
# google-services.json → android/app/
# GoogleService-Info.plist → ios/Runner/
# firebase_options.dart dosyasını kendi projenle güncelle

# 4. Uygulamayı çalıştır
flutter run
```

> **Not:** `firebase_options.dart` ve `google-services.json` dosyaları hassas bilgiler içerdiğinden `.gitignore`'da yer almaktadır. Kendi Firebase projenizi oluşturarak bu dosyaları yapılandırmanız gerekmektedir.

---

## 📁 Firebase Kurallarını Deploy Etme

```bash
firebase deploy --only firestore:rules,storage
```

---

## 🤝 Katkı

Katkıda bulunmak isterseniz:

1. Bu repoyu fork'layın
2. Yeni bir branch oluşturun (`git checkout -b feature/yeni-ozellik`)
3. Değişikliklerinizi commit edin (`git commit -m 'feat: yeni özellik eklendi'`)
4. Branch'inizi push edin (`git push origin feature/yeni-ozellik`)
5. Pull Request açın

---

## 📄 Lisans

Bu proje [MIT Lisansı](LICENSE) altında lisanslanmıştır.

---

<div align="center">

**Muhammed Ali Kandemir ve Bilal İzzettin** tarafından ortak geliştirilmiştir.

İletişim ardesleri:
kandemirmuhammedali0@gmail.com
bilalizzettin05@gmail.com

[![GitHub](https://img.shields.io/badge/GitHub-100000?style=for-the-badge&logo=github&logoColor=white)](https://github.com/KULLANICI_ADIN)

</div>
