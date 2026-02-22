# 🔐 Admin ve Developer Hesap Sistemi

> **Yazar:** Bilal  
> **Oluşturulma Tarihi:** 22 Şubat 2026  
> **Versiyon:** 1.0

Instagram Clone projesine **Admin** ve **Developer** rol sistemi eklenmiştir.

## 📋 Roller

### 1. **User (Kullanıcı)** - Varsayılan
- Normal kullanıcı yetkileri
- Post paylaşma, beğenme, yorum yapma
- Profil düzenleme

### 2. **Admin (Yönetici)**
- Tüm kullanıcı yetkilerine ek olarak:
  - ✅ Tüm kullanıcıları görüntüleme
  - ✅ Kullanıcı rollerini değiştirme
  - ✅ Kullanıcıları doğrulama (verified badge)
  - ✅ Kullanıcıları silme
  - ✅ Post'ları silme
  - ✅ Sistem istatistiklerini görüntüleme
  - ✅ Kullanıcı arama

### 3. **Developer (Geliştirici)** - En Yüksek Yetki
- Tüm admin yetkilerine ek olarak:
  - 🔧 Geliştirme araçları
  - 🔧 Sistem ayarları
  - 🔧 Veritabanı yönetimi

## 🚀 İlk Admin Oluşturma

**Otomatik İlk Admin:**
- İlk kayıt olan kullanıcı **otomatik olarak Developer** rolü alır
- Bu kullanıcı otomatik doğrulanır (verified badge)
- Sonraki kullanıcılar normal User rolü ile başlar

### İlk Admin Oluşturma Adımları:

1. **Uygulamayı başlatın:**
   ```bash
   flutter run
   ```

2. **İlk hesabı oluşturun:**
   - Signup ekranına gidin
   - Email, username, ad soyad ve şifre girin
   - "Kayıt Ol" butonuna tıklayın
   - ✨ İlk kullanıcı otomatik olarak **Developer** rolü alır!

3. **Admin Panel'e erişim:**
   - Login yapın
   - Ana sayfada "Admin Panel" butonu görünecektir
   - AppBar'da admin ikonu (🛡️) görünecektir

## 🎯 Admin Panel Özellikleri

### 📊 İstatistikler
- Toplam kullanıcı sayısı
- Toplam post sayısı
- Doğrulanmış kullanıcı sayısı
- Admin/Developer sayısı

### 👥 Kullanıcı Yönetimi
- **Tüm kullanıcıları listele**
- **Arama yapma** (username ile)
- **Rol değiştirme:**
  - User → Admin
  - Admin → Developer
  - Developer → User
- **Doğrulama (Verified Badge):**
  - Kullanıcıya mavi tik ekle/kaldır
- **Kullanıcı silme:**
  - Kullanıcı ve verileri arşivlenir
  - Soft delete (geri getirilebilir)

### 📝 İçerik Yönetimi
- Post silme yetkisi
- Uygunsuz içerik kaldırma

## 🔧 Manuel Admin Oluşturma

Eğer ilk kullanıcı developer olmadıysa veya yeni admin eklemek istiyorsanız:

### Yöntem 1: Firebase Console (Önerilen)
1. Firebase Console'a gidin
2. Firestore Database'i açın
3. `users` koleksiyonunu bulun
4. Admin yapmak istediğiniz kullanıcının dökümanını açın
5. `role` field'ını ekleyin/düzenleyin:
   - `admin` veya `developer` yazın
6. `isVerified` field'ını `true` yapın (opsiyonel)

### Yöntem 2: Kod ile (Geliştirici için)
```dart
// Admin Service kullanarak
final adminService = AdminService();

// Bir kullanıcıyı admin yap
await adminService.changeUserRole('userId', UserRole.admin);

// Bir kullanıcıyı developer yap
await adminService.changeUserRole('userId', UserRole.developer);

// Kullanıcıyı doğrula
await adminService.verifyUser('userId', true);
```

## 🎨 Admin Panel Görünümü

### Ana Sayfa - Admin Badge
```
┌─────────────────────────────┐
│  🛡️ Admin Hesabı            │
│  Tüm yetkilere erişiminiz var│
│                             │
│  [Admin Panel'e Git] 🎛️     │
└─────────────────────────────┘
```

### Admin Panel - Kullanıcı Kartı
```
┌─────────────────────────────────┐
│ 📊 İstatistikler                │
│  👥 Kullanıcılar: 150           │
│  📷 Gönderiler: 450             │
│  ✅ Doğrulanmış: 25             │
│  🛡️ Adminler: 3                │
└─────────────────────────────────┘

┌─────────────────────────────────┐
│ 🔍 [Kullanıcı ara...]          │
└─────────────────────────────────┘

┌─────────────────────────────────┐
│ 👤 Ahmet Yılmaz ✓ 🛡️           │
│    @ahmetyilmaz                 │
│                                 │
│  Email: ahmet@email.com         │
│  Role: Developer                │
│  Takipçi: 120                   │
│                                 │
│  [Rol Değiştir] [Doğrula] [Sil]│
└─────────────────────────────────┘
```

## 🔒 Güvenlik

### Firestore Security Rules
Admin işlemleri için güvenlik kuralları eklemelisiniz:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Kullanıcının admin olup olmadığını kontrol et
    function isAdmin() {
      return request.auth != null && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role in ['admin', 'developer'];
    }
    
    // Users koleksiyonu
    match /users/{userId} {
      // Herkes okuyabilir
      allow read: if request.auth != null;
      
      // Sadece kendi profilini düzenleyebilir
      allow update: if request.auth.uid == userId;
      
      // Admin'ler herhangi bir kullanıcıyı düzenleyebilir
      allow update: if isAdmin();
      
      // Admin'ler kullanıcı silebilir
      allow delete: if isAdmin();
    }
    
    // Posts koleksiyonu
    match /posts/{postId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null;
      allow update: if request.auth.uid == resource.data.userId;
      
      // Admin'ler herhangi bir post'u silebilir
      allow delete: if request.auth.uid == resource.data.userId || isAdmin();
    }
    
    // Deleted users - sadece admin'ler erişebilir
    match /deleted_users/{userId} {
      allow read, write: if isAdmin();
    }
    
    // Deleted posts - sadece admin'ler erişebilir
    match /deleted_posts/{postId} {
      allow read, write: if isAdmin();
    }
  }
}
```

## 📱 Kullanım Senaryoları

### Senaryo 1: İlk Kurulum
```
1. Uygulamayı ilk kez çalıştır
2. İlk hesabı oluştur (örn: admin@site.com)
3. ✨ Otomatik Developer rolü alınır
4. Login yap
5. Admin Panel'i aç
6. Sistem hazır!
```

### Senaryo 2: Yeni Admin Ekleme
```
1. Admin Panel'i aç
2. Kullanıcıyı ara
3. "Rol Değiştir" butonuna tıkla
4. "Admin" veya "Developer" seç
5. Kullanıcı artık admin!
```

### Senaryo 3: Kullanıcı Doğrulama
```
1. Admin Panel'i aç
2. Doğrulamak istediğin kullanıcıyı bul
3. "Doğrula" butonuna tıkla
4. ✓ Mavi tik eklendi!
```

### Senaryo 4: Problem Kullanıcı
```
1. Admin Panel'i aç
2. Problem kullanıcıyı bul
3. İşlemler:
   - Verified badge kaldır
   - Rolü User yap
   - Veya tamamen sil
```

## 🎯 Önemli Notlar

1. **İlk Developer Hesabı Korunmalı**
   - İlk hesap en yüksek yetkiye sahiptir
   - Bu hesabın şifresi güçlü olmalı
   - Firebase Console'dan takip edilmeli

2. **Rol Değişiklikleri Gerçek Zamanlı**
   - Rol değişiklikleri anında etkili olur
   - Kullanıcı logout/login yapmasına gerek yok

3. **Silinen Veriler Arşivlenir**
   - Silinen kullanıcılar `deleted_users` koleksiyonuna taşınır
   - Silinen post'lar `deleted_posts` koleksiyonuna taşınır
   - Gerekirse geri getirilebilir

4. **Admin Panel Erişimi**
   - Sadece Admin ve Developer rolleri erişebilir
   - Normal kullanıcılar admin paneli göremez
   - Kod seviyesinde kontrol edilir

## 🔄 Güncelleme Logları

### v1.0.0 - Admin Sistemi
- ✅ UserRole enum eklendi (user, admin, developer)
- ✅ UserModel'e role ve isVerified field'ları eklendi
- ✅ AdminService oluşturuldu
- ✅ Admin Panel ekranı eklendi
- ✅ İlk kullanıcı otomatik developer yapıldı
- ✅ HomeScreen'e admin butonu eklendi
- ✅ Kullanıcı yönetim özellikleri eklendi

## 🎨 Gelecek Özellikler

- [ ] Admin activity log (admin işlemlerini kaydetme)
- [ ] Toplu işlemler (çoklu kullanıcı seç ve düzenle)
- [ ] Gelişmiş arama filtreleri
- [ ] Kullanıcı istatistikleri grafikler
- [ ] Email bildirimleri (admin işlemleri için)
- [ ] 2FA (İki faktörlü doğrulama) admin hesapları için

---

**Not:** Bu sistem production ortamında kullanılmadan önce güvenlik kuralları mutlaka Firebase Console'dan ayarlanmalıdır!
