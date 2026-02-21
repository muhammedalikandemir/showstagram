# Instagram Clone - Başlangıç Adımları

## 🚀 Backend (Senin) İlk Adımlar

### 1. Firebase Projesi Oluştur

#### A. Firebase Console'da Yeni Proje
1. [Firebase Console](https://console.firebase.google.com/) adresine git
2. "Add project" butonuna tık
3. Proje adını gir: **insta_clone** (veya istediğin bir isim)
4. Google Analytics'i **devre dışı** bırak (isteğe bağlı)
5. "Create project" tıkla

#### B. Firebase Authentication Kurulumu
1. Sol menüden **"Build"** → **"Authentication"** seç
2. "Get started" butonuna tık
3. **"Email/Password"** seçeneğini etkinleştir
4. "Save" tıkla

#### C. Cloud Firestore Kurulumu
1. Sol menüden **"Build"** → **"Firestore Database"** seç
2. "Create database" tıkla
3. **Test mode** seç (production'a geçince güvenlik kurallarını ekleyeceğiz)
4. Location: **europe-west1** (veya en yakın bölge)
5. "Enable" tıkla

#### D. Firebase Storage Kurulumu
1. Sol menüden **"Build"** → **"Storage"** seç
2. "Get started" tıkla
3. **Test mode** seç
4. Location: Firestore ile aynı
5. "Done" tıkla

---

### 2. Flutter Projesine Firebase Ekle

#### Ön Gereksinimler
```powershell
# Firebase CLI kur
npm install -g firebase-tools

# Firebase'e giriş yap
firebase login

# FlutterFire CLI kur
dart pub global activate flutterfire_cli
```

#### Firebase'i Projeye Entegre Et
```powershell
# Proje dizinine git
cd "g:\Diğer bilgisayarlar\Mac'im\VSCODE\YZL321\insta_project"

# Firebase'i projeye ekle
flutterfire configure
```

Komut çalıştırıldığında:
- Firebase projesini seç (oluşturduğun **insta_clone** projesini)
- Platform seç: **Android, iOS, Web** (hepsini seç)
- Otomatik olarak `firebase_options.dart` dosyası oluşturulacak

---

### 3. Paketleri Yükle

```powershell
flutter pub get
```

---

### 4. Firebase'i Initialize Et

main.dart dosyasını güncelle:

```dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase'i initialize et
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context){
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Instagram Clone',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          child: Text(
            'Instagram Clone - Başlangıç',
            style: TextStyle(fontSize: 24),
          ),
        ),
      ),
    ); 
  }
}
```

---

### 5. Firestore Security Rules Ekle

Firebase Console → Firestore Database → Rules sekmesine git ve şunu yapıştır:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Kullanıcılar - Herkes okuyabilir, sadece kendi profilini yazabilir
    match /users/{userId} {
      allow read: if true;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Postlar - Herkes okuyabilir, kimlik doğrulanmış kullanıcılar oluşturabilir
    match /posts/{postId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && request.auth.uid == resource.data.userId;
    }
    
    // Beğeniler
    match /likes/{likeId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow delete: if request.auth != null && request.auth.uid == request.resource.data.userId;
    }
    
    // Yorumlar
    match /comments/{commentId} {
      allow read: if true;
      allow create: if request.auth != null;
      allow delete: if request.auth != null && request.auth.uid == resource.data.userId;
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
      allow delete: if request.auth != null && request.auth.uid == resource.data.userId;
    }
    
    // Bildirimler
    match /notifications/{notificationId} {
      allow read, update: if request.auth != null && request.auth.uid == resource.data.userId;
      allow create: if request.auth != null;
    }
    
    // Mesajlar
    match /chats/{chatId} {
      allow read, write: if request.auth != null;
    }
    
    match /messages/{messageId} {
      allow read, create: if request.auth != null;
    }
  }
}
```

"Publish" butonuna tıkla.

---

### 6. Firebase Storage Rules Ekle

Firebase Console → Storage → Rules sekmesine git:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    
    // Profil fotoğrafları
    match /profile_images/{userId}/{fileName} {
      allow read: if true;
      allow write: if request.auth != null 
                   && request.auth.uid == userId
                   && request.resource.size < 5 * 1024 * 1024  // 5MB limit
                   && request.resource.contentType.matches('image/.*');
    }
    
    // Post medyaları
    match /posts/{userId}/{postId}/{fileName} {
      allow read: if true;
      allow write: if request.auth != null 
                   && request.auth.uid == userId
                   && request.resource.size < 50 * 1024 * 1024  // 50MB limit
                   && (request.resource.contentType.matches('image/.*') 
                       || request.resource.contentType.matches('video/.*'));
    }
    
    // Story medyaları
    match /stories/{userId}/{storyId}/{fileName} {
      allow read: if true;
      allow write: if request.auth != null 
                   && request.auth.uid == userId
                   && request.resource.size < 20 * 1024 * 1024;  // 20MB limit
    }
  }
}
```

"Publish" butonuna tıkla.

---

### 7. Firestore Index'leri Oluştur

**ÖNEMLİ**: Index'leri manuel oluşturmana gerek yok! Firestore otomatik olarak gerekli index'leri belirleyecek.

#### Index'ler Nasıl Oluşturulur?

**Yöntem 1: Otomatik (Önerilen)** ⭐
1. Uygulamayı çalıştır ve özellikleri kullan
2. Composite index gerektiren bir sorgu çalıştığında Flutter console'da şöyle bir hata göreceksin:
   ```
   [ERROR] The query requires an index. You can create it here: 
   https://console.firebase.google.com/...
   ```
3. Bu linke tıkla → Firebase Console açılır
4. "Create Index" butonuna tık → Otomatik oluşturulur
5. 1-2 dakika bekle (index'in build olması gerekir)

**Yöntem 2: Manuel (İsteğe Bağlı)**
1. Firebase Console → **Firestore Database**
2. Sol menüden **"Indexes"** sekmesine tıkla (Data, Rules, Indexes, Usage olarak görünür)
3. Sağ üstten **"Create Index"** butonuna tıkla
4. Collection ID ve Field'ları ekle
5. "Create" tıkla

#### Gerekebilecek Index'ler (Başta Oluşturmana Gerek Yok)

Uygulama geliştikçe bu index'ler gerekebilir:

```
✓ posts: userId (ASC) + createdAt (DESC)
✓ notifications: userId (ASC) + isRead (ASC) + createdAt (DESC)
✓ comments: postId (ASC) + createdAt (ASC)
✓ follows: followerId (ASC) + createdAt (DESC)
✓ follows: followingId (ASC) + createdAt (DESC)
✓ stories: userId (ASC) + expiresAt (ASC)
```

**Not**: 
- Basit query'ler (tek field) için index gerekmez
- Sadece birden fazla field kullanan (composite) query'ler için index gerekir
- Firestore index'leri otomatik olarak önerir, sen sadece linke tıklayıp oluşturursun
- Index build süresi: Küçük veritabanları için 1-2 dakika

---

### 8. Test Kullanıcısı Oluştur

**ÖNEMLİ**: Login sayfası henüz yapılmadığı için kullanıcıyı Firebase Console'dan manuel oluşturacağız.

#### Yöntem 1: Firebase Console'dan Manuel (Şimdilik Bu)
1. Firebase Console → **Authentication**
2. **"Users"** sekmesine git
3. Sağ üstten **"Add user"** butonuna tıkla
4. Email ve şifre gir:
   - Email: `test@example.com`
   - Password: `test123456`
5. "Add user" tıkla
6. Kullanıcı oluşturuldu! ✅

**Ardından Firestore'da kullanıcı dökümanı oluştur:**
1. Firebase Console → **Firestore Database**
2. **"Start collection"** → Collection ID: `users`
3. Document ID: `[User UID from Authentication]` (Authentication'dan kopyala)
4. Field'ları ekle:
   ```
   uid: [User UID]
   email: test@example.com
   username: testuser
   displayName: Test User
   bio: ""
   photoUrl: ""
   followers: 0
   following: 0
   postCount: 0
   createdAt: [Timestamp - now]
   updatedAt: [Timestamp - now]
   ```
5. "Save" tıkla

#### Yöntem 2: Login Sayfası Yapıldıktan Sonra (İleride)
Login/Signup sayfası hazır olduğunda:
```powershell
flutter run
```
Signup ekranından kayıt ol ve AuthService otomatik olarak hem Authentication'da hem Firestore'da kullanıcı oluşturacak.

---

## 🧪 Servisleri Test Et

### Auth Servisi Test
```dart
// Test kullanıcı oluştur
final authService = AuthService();

try {
  await authService.signUp(
    email: 'test@example.com',
    password: 'test123456',
    username: 'testuser',
    displayName: 'Test User',
  );
  print('Kullanıcı oluşturuldu!');
} catch (e) {
  print('Hata: $e');
}
```

### Database Servisi Test
```dart
// Post oluştur
final dbService = DatabaseService();

try {
  final postId = await dbService.createPost(
    userId: 'USER_ID',
    mediaUrl: 'https://example.com/image.jpg',
    mediaType: 'image',
    caption: 'İlk postum!',
  );
  print('Post oluşturuldu: $postId');
} catch (e) {
  print('Hata: $e');
}
```

---

## 📚 Sık Kullanılan Backend Komutları

### Firestore Veri Ekleme (Manuel)
Firebase Console → Firestore → "Add collection" ile manuel veri ekleyebilirsin.

### Firestore Veri Okuma
```dart
// Tüm kullanıcıları listele
FirebaseFirestore.instance
    .collection('users')
    .get()
    .then((snapshot) {
      for (var doc in snapshot.docs) {
        print(doc.data());
      }
    });
```

### Storage'a Manuel Dosya Yükleme
Firebase Console → Storage → "Upload file" ile test dosyası yükleyebilirsin.

---

## 🔍 Debug ve Monitoring

### Firebase Console'dan İzle
1. **Authentication**: Kayıtlı kullanıcıları gör
2. **Firestore**: Veritabanı verilerini gör
3. **Storage**: Yüklenen dosyaları gör
4. **Usage**: Kullanım istatistiklerini gör

### Flutter'dan Log'lara Bak
```dart
// Firestore loglarını aktif et
FirebaseFirestore.setLoggingEnabled(true);
```

---

## ⚠️ Dikkat Edilmesi Gerekenler

### 1. API Key'leri Gizleme
`firebase_options.dart` dosyası hassas bilgiler içerir. `.gitignore`'a eklendiğinden emin ol:
```
# Firebase
firebase_options.dart
google-services.json
GoogleService-Info.plist
```

### 2. Security Rules
**ÖNEMLİ**: Test mode'dan production'a geçmeden önce security rules'ı güncelle!

### 3. Free Tier Limitler
- **Firestore**: 50K okuma/gün
- **Storage**: 5GB + 1GB/gün download
- Her gün limitleri kontrol et!

---

## 📝 Yapılacaklar Listesi (Backend)

### Sprint 1 - Temel Altyapı
- [x] Firebase projesi oluşturuldu
- [x] Auth servisi yazıldı
- [x] Database servisi yazıldı
- [x] Storage servisi yazıldı
- [x] User ve Post modelleri oluşturuldu
- [ ] Flutter projesine Firebase entegre et
- [ ] Security rules'ı yayınla
- [ ] Test kullanıcısı oluştur
- [ ] İlk post'u test et

### Sprint 2 - İleri Seviye Özellikler
- [ ] Story servisi yaz
- [ ] Chat servisi yaz
- [ ] Notification servisi yaz
- [ ] Comment modeli oluştur
- [ ] Story modeli oluştur

### Sprint 3 - Optimizasyon
- [ ] Index'leri oluştur
- [ ] Pagination implementasyonu
- [ ] Cache stratejileri
- [ ] Error handling iyileştirmeleri

---

## 🆘 Yardım Kaynakları

### Resmi Dokümantasyon
- [Firebase Documentation](https://firebase.google.com/docs)
- [FlutterFire Documentation](https://firebase.flutter.dev/)

### Video Tutorials
- [Fireship - Firebase in 100 Seconds](https://www.youtube.com/watch?v=vAoB4VbhRzM)
- [The Net Ninja - Flutter Firebase](https://www.youtube.com/playlist?list=PL4cUxeGkcC9j--TKIdkb3ISfRbJeJYQwC)

### Hata Çözümleri
- Firebase Console'daki "Usage" sekmesinden hataları izle
- VS Code'da "Debug Console"'dan log'lara bak
- `flutter clean` ve `flutter pub get` deneyin

---

## 🎉 Başarılı Kurulum Kontrolü

Projeyi çalıştır:
```powershell
flutter run
```

Eğer **"Firebase initialized successfully"** gibi bir mesaj görürsen, kurulum başarılı! 🚀

---

**Sonraki Adım**: Frontend arkadaşınla birlikte Login/Signup ekranlarını tasarlamaya başlayın!

Sorular için her zaman bana sorabilirsin. İyi çalışmalar! 💪
