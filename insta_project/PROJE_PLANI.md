# Instagram Clone - Proje Planı

## 📋 Proje Özeti
- **Takım**: 2 kişi (1 Backend, 1 Frontend)
- **Teknoloji**: Flutter + Firebase
- **Hedef Kullanıcı**: 10-20 hesap
- **İçerik**: 15-20 fotoğraf, 10-15 video (minimum)
- **Bütçe**: Ücretsiz (Firebase Free Tier)

---

## 🎯 Temel Özellikler

### 1. Kimlik Doğrulama (Auth)
- Email/Şifre ile kayıt
- Giriş/Çıkış
- Şifre sıfırlama
- Profil fotoğrafı

### 2. Kullanıcı Profili
- Profil bilgileri (ad, bio, profil fotoğrafı)
- Gönderi sayısı, takipçi, takip edilen sayısı
- Gönderi grid görünümü
- Profil düzenleme

### 3. Gönderi (Post) Sistemi
- Fotoğraf/Video yükleme
- Açıklama (caption)
- Konum etiketleme (opsiyonel)
- Gönderi silme/düzenleme
- Gönderi detay sayfası

### 4. Etkileşim (Engagement)
- Beğeni (like)
- Yorum (comment)
- Yorum beğenme
- Kaydetme (save)

### 5. Takip Sistemi (Social Graph)
- Kullanıcı takip etme/takipten çıkma
- Takipçi listesi
- Takip edilen listesi
- Takip durumunu gerçek zamanlı güncelleme

### 6. Ana Akış (Feed)
- Takip edilen kullanıcıların gönderileri
- Kronolojik sıralama
- Infinite scroll (sayfalama)
- Pull-to-refresh

### 7. Story Özelliği
- 24 saatlik story paylaşma
- Story görüntüleme
- Story'leri kronolojik sıralama
- Otomatik silme (24 saat sonra)
- Görüntüleme sayısı

### 8. Keşfet (Explore)
- Tüm gönderileri görüntüleme
- Grid layout
- Popüler gönderiler (beğeni sayısına göre)

### 9. Bildirimler (Notifications)
- Beğeni bildirimi
- Yorum bildirimi
- Takip bildirimi
- Gerçek zamanlı bildirimler

### 10. Mesajlaşma (Chat) - Basitleştirilmiş
- Kullanıcılar arası direkt mesaj
- Mesaj listesi
- Gerçek zamanlı mesajlaşma
- Okundu bilgisi

### 11. Arama
- Kullanıcı arama
- Arama geçmişi

---

## 🏗️ Firebase Servisleri ve Mimari

### Kullanılacak Firebase Servisleri

#### 1. **Firebase Authentication**
- Email/Password authentication
- **Free Tier**: Sınırsız kullanıcı ✅

#### 2. **Cloud Firestore**
- NoSQL veritabanı
- Gerçek zamanlı senkronizasyon
- **Free Tier Limitleri**:
  - 1 GB depolama ✅
  - 50,000 okuma/gün ✅
  - 20,000 yazma/gün ✅
  - 20,000 silme/gün ✅

#### 3. **Firebase Storage**
- Fotoğraf ve video depolama
- **Free Tier**: 5 GB depolama ✅
- 1 GB/day indirme ✅
- 20,000 upload/gün ✅

#### 4. **Cloud Functions (Opsiyonel - Ücretsiz Kullanım)**
- Otomatik story silme
- Bildirim gönderme
- **Free Tier**: 2M çağrı/ay ✅

#### 5. **Firebase Cloud Messaging (FCM)**
- Push notifications
- **Free Tier**: Sınırsız ✅

---

## 📊 Firestore Veri Modeli

### Collections Yapısı

```
users/
  {userId}/
    - uid: string
    - username: string (unique)
    - email: string
    - displayName: string
    - bio: string
    - photoUrl: string
    - followers: number
    - following: number
    - postCount: number
    - createdAt: timestamp
    - updatedAt: timestamp

posts/
  {postId}/
    - postId: string
    - userId: string (post sahibi)
    - imageUrl: string (veya videoUrl)
    - mediaType: string (image/video)
    - caption: string
    - likes: number
    - commentCount: number
    - createdAt: timestamp
    - updatedAt: timestamp

likes/
  {likeId}/
    - userId: string
    - postId: string
    - createdAt: timestamp

comments/
  {commentId}/
    - commentId: string
    - postId: string
    - userId: string
    - text: string
    - likes: number
    - createdAt: timestamp

follows/
  {followId}/
    - followerId: string (takip eden)
    - followingId: string (takip edilen)
    - createdAt: timestamp

stories/
  {storyId}/
    - storyId: string
    - userId: string
    - mediaUrl: string
    - mediaType: string (image/video)
    - createdAt: timestamp
    - expiresAt: timestamp (createdAt + 24 saat)
    - views: number

storyViews/
  {viewId}/
    - storyId: string
    - userId: string
    - viewedAt: timestamp

notifications/
  {notificationId}/
    - userId: string (bildirim alan)
    - fromUserId: string (bildirim gönderen)
    - type: string (like, comment, follow)
    - postId: string (varsa)
    - text: string
    - isRead: boolean
    - createdAt: timestamp

chats/
  {chatId}/
    - participants: [userId1, userId2]
    - lastMessage: string
    - lastMessageTime: timestamp
    - updatedAt: timestamp

messages/
  {messageId}/
    - chatId: string
    - senderId: string
    - receiverId: string
    - text: string
    - isRead: boolean
    - createdAt: timestamp
```

---

## 🔐 Güvenlik Kuralları (Security Rules)

### Firestore Rules Örneği
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Kullanıcı sadece kendi profilini güncelleyebilir
    match /users/{userId} {
      allow read: if true;
      allow write: if request.auth.uid == userId;
    }
    
    // Herkes gönderi okuyabilir, sadece sahibi yazabilir
    match /posts/{postId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth.uid == resource.data.userId;
    }
    
    // Beğeniler - sadece kendi beğenisini ekleyip silebilir
    match /likes/{likeId} {
      allow read: if true;
      allow create, delete: if request.auth.uid == request.resource.data.userId;
    }
    
    // Yorumlar
    match /comments/{commentId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow delete: if request.auth.uid == resource.data.userId;
    }
    
    // Takip sistemi
    match /follows/{followId} {
      allow read: if true;
      allow create, delete: if request.auth != null;
    }
    
    // Story'ler
    match /stories/{storyId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow delete: if request.auth.uid == resource.data.userId;
    }
    
    // Bildirimler - sadece kendi bildirimlerini görebilir
    match /notifications/{notificationId} {
      allow read, update: if request.auth.uid == resource.data.userId;
      allow create: if request.auth != null;
    }
    
    // Mesajlar
    match /chats/{chatId} {
      allow read, write: if request.auth.uid in resource.data.participants;
    }
    
    match /messages/{messageId} {
      allow read, create: if request.auth != null;
    }
  }
}
```

### Storage Rules
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Profil fotoğrafları
    match /profile_images/{userId}/{allPaths=**} {
      allow read: if true;
      allow write: if request.auth.uid == userId 
                   && request.resource.size < 5 * 1024 * 1024  // 5MB
                   && request.resource.contentType.matches('image/.*');
    }
    
    // Post medya dosyaları
    match /posts/{userId}/{postId}/{allPaths=**} {
      allow read: if true;
      allow write: if request.auth.uid == userId
                   && request.resource.size < 50 * 1024 * 1024  // 50MB
                   && (request.resource.contentType.matches('image/.*') 
                       || request.resource.contentType.matches('video/.*'));
    }
    
    // Story medya dosyaları
    match /stories/{userId}/{storyId}/{allPaths=**} {
      allow read: if true;
      allow write: if request.auth.uid == userId
                   && request.resource.size < 20 * 1024 * 1024  // 20MB
                   && (request.resource.contentType.matches('image/.*') 
                       || request.resource.contentType.matches('video/.*'));
    }
  }
}
```

---

## 📱 Flutter Paket Bağımlılıkları

```yaml
dependencies:
  flutter:
    sdk: flutter
  
  # Firebase
  firebase_core: ^3.8.0
  firebase_auth: ^5.3.3
  cloud_firestore: ^5.5.0
  firebase_storage: ^12.3.6
  firebase_messaging: ^15.1.5
  
  # State Management
  provider: ^6.1.2
  # veya
  # riverpod: ^2.6.1
  
  # UI & UX
  cached_network_image: ^3.4.1
  image_picker: ^1.1.2
  video_player: ^2.9.2
  photo_view: ^0.15.0
  flutter_staggered_grid_view: ^0.7.0
  shimmer: ^3.0.0
  
  # Utilities
  intl: ^0.20.1
  timeago: ^3.7.0
  uuid: ^4.5.1
  path: ^1.9.1
  
  # Icon
  cupertino_icons: ^1.0.8
```

---

## 🎨 Proje Klasör Yapısı

```
lib/
├── main.dart
├── models/
│   ├── user_model.dart
│   ├── post_model.dart
│   ├── comment_model.dart
│   ├── story_model.dart
│   ├── notification_model.dart
│   └── message_model.dart
├── providers/
│   ├── auth_provider.dart
│   ├── user_provider.dart
│   ├── post_provider.dart
│   └── notification_provider.dart
├── services/
│   ├── auth_service.dart
│   ├── database_service.dart
│   ├── storage_service.dart
│   └── notification_service.dart
├── screens/
│   ├── auth/
│   │   ├── login_screen.dart
│   │   └── signup_screen.dart
│   ├── home/
│   │   ├── home_screen.dart
│   │   └── feed_screen.dart
│   ├── search/
│   │   └── search_screen.dart
│   ├── post/
│   │   ├── add_post_screen.dart
│   │   ├── post_detail_screen.dart
│   │   └── comments_screen.dart
│   ├── profile/
│   │   ├── profile_screen.dart
│   │   └── edit_profile_screen.dart
│   ├── story/
│   │   ├── add_story_screen.dart
│   │   └── story_view_screen.dart
│   ├── notifications/
│   │   └── notifications_screen.dart
│   └── chat/
│       ├── chats_screen.dart
│       └── chat_detail_screen.dart
├── widgets/
│   ├── post_card.dart
│   ├── story_circle.dart
│   ├── user_tile.dart
│   └── custom_button.dart
└── utils/
    ├── constants.dart
    ├── helpers.dart
    └── validators.dart
```

---

## 🚀 Implementasyon Roadmap'i

### **Sprint 1: Temel Altyapı (1 Hafta)**
Backend (Sen):
- [ ] Firebase projesi kurulumu
- [ ] Authentication servisi implementasyonu
- [ ] Firestore veri modelleri oluşturma
- [ ] Security Rules yazma
- [ ] User CRUD işlemleri

Frontend:
- [ ] Proje yapısı oluşturma
- [ ] Login/Signup UI
- [ ] Authentication state management
- [ ] Navigation yapısı

### **Sprint 2: Profil & Post Sistemi (1.5 Hafta)**
Backend (Sen):
- [ ] Post CRUD servisleri
- [ ] Storage entegrasyonu
- [ ] Image/Video upload optimizasyonu
- [ ] Post feed algoritması
- [ ] Profil güncellemeleri

Frontend:
- [ ] Profil sayfası UI
- [ ] Post oluşturma ekranı
- [ ] Image picker entegrasyonu
- [ ] Feed ekranı

### **Sprint 3: Sosyal Etkileşim (1 Hafta)**
Backend (Sen):
- [ ] Like sistemi
- [ ] Comment sistemi
- [ ] Follow/Unfollow sistemi
- [ ] Followers/Following query optimizasyonu
- [ ] Etkileşim counter'ları

Frontend:
- [ ] Like/Comment UI
- [ ] Takip butonu
- [ ] Followers/Following listesi
- [ ] Post detay sayfası

### **Sprint 4: Story & Keşfet (1 Hafta)**
Backend (Sen):
- [ ] Story CRUD servisleri
- [ ] 24 saat sonra otomatik silme (Cloud Function)
- [ ] Story view tracking
- [ ] Explore feed query'leri

Frontend:
- [ ] Story oluşturma UI
- [ ] Story görüntüleme ekranı
- [ ] Keşfet sayfası grid layout
- [ ] Story circle animasyonları

### **Sprint 5: Bildirimler & Mesajlaşma (1 Hafta)**
Backend (Sen):
- [ ] FCM kurulumu
- [ ] Notification servisi
- [ ] Realtime notification trigger'ları
- [ ] Chat servisi
- [ ] Mesaj gönderme/alma

Frontend:
- [ ] Bildirim listesi UI
- [ ] Push notification handling
- [ ] Chat ekranı
- [ ] Mesaj listesi

### **Sprint 6: Optimizasyon & Test (1 Hafta)**
Backend (Sen):
- [ ] Query optimizasyonları
- [ ] Index'lerin ayarlanması
- [ ] Pagination implementasyonu
- [ ] Cache stratejileri
- [ ] Error handling

Frontend:
- [ ] Loading states
- [ ] Error handling
- [ ] UI/UX iyileştirmeleri
- [ ] Performance optimizasyonu

---

## 💰 Maliyet Analizi (Free Tier)

### Senaryonuz için Hesaplama
- **20 kullanıcı**
- **20 fotoğraf** (ortalama 2MB = 40MB)
- **15 video** (ortalama 10MB = 150MB)
- **Toplam medya**: ~200MB
- **Günlük aktif kullanıcı**: 10-15

### Firestore Kullanımı (Günlük)
| İşlem | Tahmin | Limit | Durum |
|-------|--------|-------|-------|
| Okuma | ~2,000 | 50,000 | ✅ %4 |
| Yazma | ~500 | 20,000 | ✅ %2.5 |
| Depolama | ~50MB | 1GB | ✅ %5 |

### Storage Kullanımı
| İşlem | Tahmin | Limit | Durum |
|-------|--------|-------|-------|
| Depolama | ~200MB | 5GB | ✅ %4 |
| Upload | ~50/gün | 20,000 | ✅ %0.25 |
| Download | ~200MB/gün | 1GB | ✅ %20 |

**Sonuç**: Projeniz rahatça Firebase Free Tier içinde kalır! ✅

---

## ⚡ Performans & Optimizasyon Stratejileri

### 1. **Stream Kullanımı (Gerçek Zamanlı Veri)**
```dart
// ❌ Yanlış: Tüm veriyi indirme
Future<List<Post>> getAllPosts() async {
  final snapshot = await firestore.collection('posts').get();
  return snapshot.docs.map((doc) => Post.fromDoc(doc)).toList();
}

// ✅ Doğru: Stream ile gerçek zamanlı
Stream<List<Post>> getPostsStream() {
  return firestore
      .collection('posts')
      .orderBy('createdAt', descending: true)
      .limit(20)
      .snapshots()
      .map((snapshot) => 
          snapshot.docs.map((doc) => Post.fromDoc(doc)).toList());
}
```

### 2. **Pagination (Sayfalama)**
```dart
// Son gösterilen dökümanı takip et
DocumentSnapshot? lastDocument;

Future<List<Post>> loadMorePosts() async {
  Query query = firestore
      .collection('posts')
      .orderBy('createdAt', descending: true)
      .limit(10);
  
  if (lastDocument != null) {
    query = query.startAfterDocument(lastDocument!);
  }
  
  final snapshot = await query.get();
  if (snapshot.docs.isNotEmpty) {
    lastDocument = snapshot.docs.last;
  }
  
  return snapshot.docs.map((doc) => Post.fromDoc(doc)).toList();
}
```

### 3. **Cache Stratejisi**
```dart
// Firestore cache ayarları
FirebaseFirestore.instance.settings = const Settings(
  persistenceEnabled: true,
  cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
);

// Önce cache'den oku, sonra network'ten güncelle
firestore
    .collection('posts')
    .doc(postId)
    .snapshots(includeMetadataChanges: true)
    .listen((snapshot) {
      if (snapshot.metadata.isFromCache) {
        // Cache'den geldi
      } else {
        // Network'ten geldi
      }
    });
```

### 4. **Image Optimization**
```dart
// Image'i yüklemeden önce sıkıştır
import 'package:image/image.dart' as img;

Future<File> compressImage(File file) async {
  final image = img.decodeImage(file.readAsBytesSync());
  if (image == null) return file;
  
  // Resize et (max 1080px)
  final resized = img.copyResize(image, width: 1080);
  
  // JPEG olarak sıkıştır (quality: 85)
  final compressed = img.encodeJpg(resized, quality: 85);
  
  // Geçici dosyaya kaydet
  final tempFile = File('${file.path}_compressed.jpg');
  await tempFile.writeAsBytes(compressed);
  
  return tempFile;
}
```

### 5. **Composite Queries için Index'ler**
```javascript
// Firestore Console -> Indexes
// Örnek: Feed için
Collection: posts
Fields: 
  - userId (Ascending)
  - createdAt (Descending)

// Örnek: Notifications için
Collection: notifications
Fields:
  - userId (Ascending)
  - isRead (Ascending)
  - createdAt (Descending)
```

---

## 🔥 Backend (Senin) Sorumlulukların

### 1. **Firebase Kurulumu**
- Firebase Console'da proje oluştur
- iOS, Android, Web konfigürasyonları
- FlutterFire CLI ile otomatik setup

### 2. **Servis Katmanı**
Tüm backend işlemleri için servis sınıfları yaz:
- `AuthService`: Kimlik doğrulama
- `DatabaseService`: Firestore işlemleri
- `StorageService`: Dosya yükleme
- `NotificationService`: FCM entegrasyonu

### 3. **Veri Modelleri**
- JSON serialization/deserialization
- `fromJson()` ve `toJson()` metodları
- Validation logic'leri

### 4. **Cloud Functions** (Opsiyonel)
```javascript
// Story otomatik silme
exports.deleteExpiredStories = functions.pubsub
    .schedule('every 1 hours')
    .onRun(async (context) => {
      const now = admin.firestore.Timestamp.now();
      const snapshot = await admin.firestore()
          .collection('stories')
          .where('expiresAt', '<=', now)
          .get();
      
      const batch = admin.firestore().batch();
      snapshot.docs.forEach(doc => {
        batch.delete(doc.ref);
      });
      
      await batch.commit();
      console.log(`Deleted ${snapshot.size} expired stories`);
    });

// Bildirim gönderme
exports.sendNotificationOnLike = functions.firestore
    .document('likes/{likeId}')
    .onCreate(async (snap, context) => {
      const like = snap.data();
      
      // Post sahibini bul
      const postDoc = await admin.firestore()
          .collection('posts')
          .doc(like.postId)
          .get();
      
      const postOwnerId = postDoc.data().userId;
      
      // Notification oluştur
      await admin.firestore().collection('notifications').add({
        userId: postOwnerId,
        fromUserId: like.userId,
        type: 'like',
        postId: like.postId,
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });
      
      // FCM bildirim gönder (opsiyonel)
      // ...
    });
```

### 5. **Security & Validation**
- Firestore Security Rules
- Storage Security Rules
- Input validation
- Rate limiting (Cloud Functions ile)

---

## 🎓 Öğrenme Kaynakları

### Firebase
- [Firebase Documentation](https://firebase.google.com/docs)
- [FlutterFire Documentation](https://firebase.flutter.dev/)
- [Firestore Best Practices](https://firebase.google.com/docs/firestore/best-practices)

### Flutter State Management
- [Provider Package](https://pub.dev/packages/provider)
- [Riverpod Documentation](https://riverpod.dev/)

### Video Tutorials
- Fireship.io - Firebase Mini Kursu
- The Net Ninja - Flutter & Firebase
- Reso Coder - Flutter Architecture

---

## ✅ Başarı Kriterleri

### Minimum Viable Product (MVP)
- [ ] Kullanıcı kayıt/giriş
- [ ] Profil oluşturma
- [ ] Post paylaşma (fotoğraf)
- [ ] Feed görüntüleme
- [ ] Beğeni/Yorum yapma
- [ ] Takip sistemi

### Full Features
- [ ] Video desteği
- [ ] Story özelliği
- [ ] Bildirimler
- [ ] Mesajlaşma
- [ ] Keşfet sayfası
- [ ] Arama özelliği

### Bonus Features (Zamanınız kalırsa)
- [ ] Hashtag sistemi
- [ ] Mention (@kullanıcı)
- [ ] Gönderi kaydetme (bookmark)
- [ ] Arşiv özelliği
- [ ] Dark mode

---

## 🚨 Dikkat Edilmesi Gerekenler

### 1. **Free Tier Limitlerini Aşmamak**
- Query'leri optimize et
- Pagination kullan
- Cache yönetimi yap
- Gereksiz okuma yapma

### 2. **Güvenlik**
- Her zaman Security Rules yaz
- Kullanıcı input'larını validate et
- Sensitive data'yı client'ta tutma

### 3. **User Experience**
- Loading states göster
- Error handling yap
- Offline support sağla
- Smooth animasyonlar

### 4. **Kod Kalitesi**
- Clean Architecture kullan
- Reusable widget'lar oluştur
- State management düzgün kullan
- Kod dokümantasyonu yaz

---

## 📅 Tahmini Süre: 6-7 Hafta

**Sprint Dağılımı**:
- Sprint 1: Temel altyapı (1 hafta)
- Sprint 2: Profil & Post (1.5 hafta)
- Sprint 3: Sosyal özellikler (1 hafta)
- Sprint 4: Story & Keşfet (1 hafta)
- Sprint 5: Bildirim & Mesajlaşma (1 hafta)
- Sprint 6: Test & Optimizasyon (1 hafta)

---

## 🎯 İlk Adımlar (Hemen Başla!)

### Backend (Sen)
1. Firebase Console'da proje oluştur
2. Flutter projesine Firebase ekle (`flutterfire configure`)
3. `pubspec.yaml`'a Firebase paketlerini ekle
4. AuthService yaz
5. DatabaseService temellerini at

### Frontend (Arkadaşın)
1. Login/Signup UI'sını tasarla
2. Navigation yapısını kur
3. Provider/Riverpod setup'ı yap
4. Temel widget'ları oluştur

---

**Başarılar! 🚀** Sorularınız olursa her zaman sorabilirsiniz.
