# INSTA_PROJECT — AI AGENT EXECUTION PLAN
> Bu plan bir AI agent'ın projeyi sıfırdan okuyup, sırayla uygulayabileceği şekilde hazırlanmıştır.
> Her görev bağımsız, test edilebilir ve atomik adımlardan oluşmaktadır.
> Öncelik sırası: 🔴 Kritik → 🟠 Önemli → 🟡 Geliştirme → 🟢 Yeni Özellik

---

## PROJE GENEL DURUMU

**Platform:** Flutter (Dart), Firebase (Auth + Firestore + Storage + Messaging)
**State Management:** Provider
**Mimari:** Feature-based klasör yapısı (`lib/features/`, `lib/services/`, `lib/models/`)
**Hedef:** Instagram benzeri sosyal medya uygulaması

### Mevcut Çalışan Özellikler
- Firebase Auth (kayıt, giriş, çıkış, şifre değiştirme, hesap silme)
- Firestore CRUD (kullanıcı, post, beğeni, yorum, takip, kaydetme, engelleme, DM, story)
- Firebase Storage (profil fotoğrafı, post medyası, story medyası)
- Provider ile tema (karanlık/aydınlık) ve kullanım şartları state yönetimi
- Alt navigasyon (Feed, Arama, Reels, Aktivite, Profil)
- DM (mesajlaşma) sistemi — gerçek Firebase bağlantılı
- Profil sayfası — gerçek Firebase bağlantılı
- Story sistemi — gerçek Firebase bağlantılı
- Admin paneli — rol tabanlı (user / admin / developer)

### Placeholder / Eksik Özellikler
- `ReelsPage` → sadece "Reels UI" yazıyor, tamamen boş
- `ActivityPage` → hardcoded sahte veriler, Firebase bağlantısı yok
- Firebase Messaging → paketi kurulu ama hiç uygulanmamış

---

## BÖLÜM 1 — KRİTİK BUG DÜZELTMELERİ (ÖNCE BUNLAR YAPILMALI)

### GÖREV 1.1 — likePost ve unlikePost Atomic Hale Getirilmeli
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~460–490

**Problem:**
```dart
// YANLIŞ — iki ayrı await: ilki başarılı, ikincisi crash olursa sayaç tutarsız kalır
await likeRef.set({...});
await _firestore.collection('posts').doc(postId).update({'likes': FieldValue.increment(1)});
```

**Çözüm:** `WriteBatch` kullanılmalı:
```dart
Future<void> likePost(String postId, String userId) async {
  try {
    final likeRef = _firestore.collection('likes').doc('${userId}_$postId');
    final postRef = _firestore.collection('posts').doc(postId);
    final batch = _firestore.batch();
    batch.set(likeRef, {
      'userId': userId,
      'postId': postId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(postRef, {'likes': FieldValue.increment(1)});
    await batch.commit();
  } catch (e) {
    throw Exception('Beğeni eklenemedi: $e');
  }
}

Future<void> unlikePost(String postId, String userId) async {
  try {
    final likeRef = _firestore.collection('likes').doc('${userId}_$postId');
    final postRef = _firestore.collection('posts').doc(postId);
    final batch = _firestore.batch();
    batch.delete(likeRef);
    batch.update(postRef, {'likes': FieldValue.increment(-1)});
    await batch.commit();
  } catch (e) {
    throw Exception('Beğeni kaldırılamadı: $e');
  }
}
```

---

### GÖREV 1.2 — addComment ve deleteComment Atomic Hale Getirilmeli
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~499–560

**Problem:** addComment ve deleteComment da aynı şekilde iki ayrı await ile yazılmış, tutarsızlık riski var.

**Çözüm:** batch kullan (likePost ile aynı pattern).
- `addComment`: `batch.set(commentRef, {...})` + `batch.update(postRef, {'commentCount': FieldValue.increment(1)})`
- `deleteComment`: `batch.delete(commentRef)` + `batch.update(postRef, {'commentCount': FieldValue.increment(-1)})`

---

### GÖREV 1.3 — blockUser Takip İlişkisini Kaldırmalı
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~872–932

**Problem:** `blockUser` sadece `blocks` koleksiyonuna yazıyor. Engellenen kullanıcı takipçi listesinde kalmaya devam ediyor.

**Çözüm:** Engelleme sırasında karşılıklı takip ilişkileri de silinmeli:
```dart
Future<void> blockUser(String currentUserId, String targetUserId) async {
  try {
    final batch = _firestore.batch();

    // 1. block kaydı oluştur
    batch.set(
      _firestore.collection('blocks').doc('${currentUserId}_$targetUserId'),
      {'blockerId': currentUserId, 'blockedId': targetUserId, 'createdAt': FieldValue.serverTimestamp()},
    );

    // 2. currentUser → targetUser takibini kaldır (varsa)
    batch.delete(_firestore.collection('follows').doc('${currentUserId}_$targetUserId'));

    // 3. targetUser → currentUser takibini kaldır (varsa)
    batch.delete(_firestore.collection('follows').doc('${targetUserId}_${currentUserId}'));

    await batch.commit();

    // 4. Sayaçları senkronize et
    await _syncFollowCounters(currentUserId);
    await _syncFollowCounters(targetUserId);
  } catch (e) {
    throw Exception('Kullanıcı engellenemedi: $e');
  }
}
```
**Not:** Takip dokümanı daha önce `.delete()` ile silinmişse bile WriteBatch hata fırlatmaz, güvenli.

---

### GÖREV 1.4 — deleteUserData DM Verilerini de Silmeli
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~1062–1136

**Problem:** `deleteUserData` şu an `dm_threads`'leri temizlemiyor. Kullanıcı silinse bile o kullanıcının mesajlaştığı thread'ler ve mesajlar Firestore'da kalıyor.

**Çözüm:**
```dart
// deleteUserData içinde, "Kullanıcı dokümanını sil" satırından önce ekle:

// DM thread'lerini temizle
final dmThreadsSnap = await _firestore
    .collection('dm_threads')
    .where('participants', arrayContains: userId)
    .get();

for (final threadDoc in dmThreadsSnap.docs) {
  // subcollection messages'ı da sil
  final messagesSnap = await threadDoc.reference.collection('messages').get();
  for (int i = 0; i < messagesSnap.docs.length; i += 499) {
    final end = (i + 499) > messagesSnap.docs.length ? messagesSnap.docs.length : i + 499;
    final msgBatch = _firestore.batch();
    for (final msg in messagesSnap.docs.sublist(i, end)) {
      msgBatch.delete(msg.reference);
    }
    await msgBatch.commit();
  }
  await threadDoc.reference.delete();
}
```

---

### GÖREV 1.5 — deleteUserData Çift Silme Sorunu
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~1062–1136

**Problem:**
1. `postsSnap.docs` için `deletePost()` çağrılıyor → bu zaten `likes` ve `comments`'leri siliyor.
2. Ardından aynı fonksiyon `likesSnap` ve `commentsSnap`'ı tekrar çekip silmeye çalışıyor.
→ Zaten silinmiş dokümanları silmeye çalışmak gereksiz Firestore okuma + write.

**Çözüm:** Post'lara ait like/comment'ler `deletePost()` içinde zaten temizlendiği için `deleteUserData` içindeki `likesSnap` ve `commentsSnap` sorgularını **sadece bu kullanıcının başkalarının postlarına yaptığı** like/comment'leri kapsaması için düzenlenmeli:
```dart
// Sadece silinmemiş (başkalarına ait) beğenileri sil
final likesSnap = await _firestore
    .collection('likes')
    .where('userId', isEqualTo: userId)
    .get();
// (Bu zaten doğru — userId bu kullanıcı, postId'si farklı olanlar)
// Ancak kullanıcının kendi postlarına yaptığı beğeniler deletePost() ile zaten silinmiş.
// Firestore batch.delete() idem-potent olduğu için hata vermez,
// ama gereksiz okuma maliyeti vardır.
// --- DÜZELTME: Sadece başkalarının postlarına yapılan beğenileri sil ---
```

**Basit çözüm:** `deleteUserData`'da postları silerken likes/comments'i toplu olarak tek batch'te sil, `deletePost()` fonksiyonunu çağırma:
```dart
// Post'ları ve bağımlılarını del:
final postsSnap = await _firestore.collection('posts').where('userId', isEqualTo: userId).get();
for (final doc in postsSnap.docs) {
  // storage sil (opsiyonel)
  // likes/comments bu batch'te silinecek, ayrıca deletePost çağırma
}
// postsSnap.docs'u allDocs listesine ekle, tek batch'te sil.
```

---

## BÖLÜM 2 — OPTİMİZASYON GÖREVLER

### GÖREV 2.1 — getActiveStories Sunucu Taraflı Filtreleme
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~175–235

**Problem:**
```dart
// TÜM story'ler indiriliyor, sonra client'ta filtreleniyor
.collection('stories')
.where('userId', isEqualTo: userId)
.snapshots() // expiresAt filtresi YOK
```

**Çözüm:** Firestore tarafında filtrele:
```dart
// getActiveStories stream
Stream<List<Map<String, dynamic>>> getActiveStories(String userId) {
  return _firestore
      .collection('stories')
      .where('userId', isEqualTo: userId)
      .where('expiresAt', isGreaterThan: Timestamp.now()) // sunucuda filtrele
      .orderBy('expiresAt')
      .snapshots()
      .map((snapshot) => snapshot.docs.map((doc) => <String, dynamic>{...doc.data()}).toList());
}

// getActiveStoriesOnce - aynı şekilde güncelle
Future<List<Map<String, dynamic>>> getActiveStoriesOnce(String userId) async {
  final snapshot = await _firestore
      .collection('stories')
      .where('userId', isEqualTo: userId)
      .where('expiresAt', isGreaterThan: Timestamp.now())
      .orderBy('expiresAt')
      .get();
  return snapshot.docs.map((doc) => <String, dynamic>{...doc.data()}).toList();
}
```
**Firestore Index:** `stories` koleksiyonu için `userId ASC + expiresAt ASC` composite index gerekli (Firebase Console'dan ekle).

---

### GÖREV 2.2 — getUserPosts Sıralamayı Sunucuya Taşı
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~400–420

**Problem:** `orderBy` yok, tüm postlar çekiliyor, Dart'ta sıralanıyor.

**Çözüm:**
```dart
Stream<List<PostModel>> getUserPosts(String userId) {
  return _firestore
      .collection('posts')
      .where('userId', isEqualTo: userId)
      .orderBy('createdAt', descending: true) // sunucuda sırala
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList());
}
```
**Firestore Index:** `posts` koleksiyonu için `userId ASC + createdAt DESC` composite index gerekli.

---

### GÖREV 2.3 — getExplorePosts Pagination ve Sıralama Ekle
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~435–455

**Problem:** 200 post sırasız çekiliyor, pagination yok.

**Çözüm:**
```dart
Future<List<PostModel>> getExplorePosts({
  DocumentSnapshot? lastDocument,
  int limit = 30,
}) async {
  try {
    Query query = _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit);
    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }
    final snapshot = await query.get();
    return snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList();
  } catch (e) {
    throw Exception('Keşfet postları yüklenemedi: $e');
  }
}
```
**SearchPage'de güncelleme gerekli:** `_buildExploreGrid` metodunda `StreamBuilder` yerine `FutureBuilder` + `ScrollController` ile sonsuz scroll eklenecek.

---

### GÖREV 2.4 — getFeedPosts Aşırı Firestore Sorgu Maliyeti
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~367–410

**Problem:** `async*` + `await for` kombinasyonu: her follow değişikliğinde 30'a bölünmüş batch sorgular yeniden çalışıyor. Kullanıcı 100 kişi takip ediyorsa = 4 query/follow-değişikliği = çok pahalı.

**Çözüm:** Feed'i iki aşamaya böl:
1. `getFollowedUserIds(userId)` → Stream<List<String>>
2. Her ID listesi değiştiğinde sadece post'ları `Future` olarak çek (stream değil)

```dart
// Feed için takip edilen kullanıcı ID'lerini stream olarak al
Stream<List<String>> getFollowedUserIds(String userId) {
  return _firestore
      .collection('follows')
      .where('followerId', isEqualTo: userId)
      .snapshots()
      .map((s) => s.docs.map((d) => d.data()['followingId'] as String).toList());
}

// HomePage'de bu stream'i dinle, değişince fetchFeedPosts() çağır
// fetchFeedPosts bir Future olarak çalışır — stream değil
Future<List<PostModel>> fetchFeedPosts(List<String> userIds, {int limit = 20}) async {
  if (userIds.isEmpty) return [];
  final feedUserIds = <String>{userIds.first, ...userIds}.toList();
  final allPosts = <PostModel>[];
  for (int i = 0; i < feedUserIds.length; i += _whereInBatchSize) {
    final end = (i + _whereInBatchSize) > feedUserIds.length ? feedUserIds.length : i + _whereInBatchSize;
    final snap = await _firestore
        .collection('posts')
        .where('userId', whereIn: feedUserIds.sublist(i, end))
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    allPosts.addAll(snap.docs.map((d) => PostModel.fromDocument(d)));
  }
  allPosts.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
  return allPosts.take(limit).toList();
}
```

---

### GÖREV 2.5 — _syncFollowCounters Gereksiz Çift Okuma
**Dosya:** `lib/services/database_service.dart`
**Satır:** ~695–720

**Problem:** `followUser`/`unfollowUser` transaction içinde zaten `FieldValue.increment` ile sayacı güncelliyor. Ardından `_syncFollowCounters` çağrılarak 2 ek okuma + 1 write yapılıyor.

**Çözüm:** `_syncFollowCounters` çağrılarını `followUser` ve `unfollowUser`'dan kaldır. Transaction'daki increment yeterli. `_syncFollowCounters`'ı yalnızca admin düzeltme aracı olarak bırak veya private yardımcı fonksiyon olarak dokümante et.

```dart
// followUser: transaction bloğunun sonundan sonra bu satırları KALDIR:
// await _syncFollowCounters(followerId);
// await _syncFollowCounters(followingId);
```

---

## BÖLÜM 3 — EKSİK SAYFA UYGULAMALARI

### GÖREV 3.1 — ActivityPage Firebase'e Bağlanmalı
**Dosya:** `lib/features/activity/presentation/pages/activity_page.dart`

**Mevcut durum:** Tamamen sahte verilerle dolu StatelessWidget.

**Hedef:** Gerçek Firestore bildirimleri — aşağıdaki aksiyon türleri:
- Biri postunu beğendi → `likes` koleksiyonu: `postId` sahibine bildirim
- Biri seni takip etti → `follows` koleksiyonu
- Biri postuna yorum yaptı → `comments` koleksiyonu

**Uygulama Planı:**

**Adım 1 — Firestore `notifications` koleksiyonu oluştur:**
```
notifications/{notificationId}
  recipientId: string     // bildirimi alacak kullanıcı
  senderId: string        // bildirimi tetikleyen kullanıcı
  type: string            // 'like' | 'follow' | 'comment' | 'mention'
  postId: string?         // like/comment için
  commentText: string?    // comment için
  isRead: bool
  createdAt: Timestamp
```

**Adım 2 — DatabaseService'e bildirim metodları ekle:**
```dart
// Bildirim oluştur (likePost, followUser, addComment içinden çağrılacak)
Future<void> _createNotification({
  required String recipientId,
  required String senderId,
  required String type,
  String? postId,
  String? commentText,
}) async {
  if (recipientId == senderId) return; // kendi aksiyonlarına bildirim gönderme
  await _firestore.collection('notifications').add({
    'recipientId': recipientId,
    'senderId': senderId,
    'type': type,
    'postId': postId,
    'commentText': commentText,
    'isRead': false,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

// Bildirimleri stream olarak al
Stream<List<Map<String, dynamic>>> getNotifications(String userId) {
  return _firestore
      .collection('notifications')
      .where('recipientId', isEqualTo: userId)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
}

// Bildirimi okundu olarak işaretle
Future<void> markNotificationRead(String notificationId) async {
  await _firestore.collection('notifications').doc(notificationId).update({'isRead': true});
}

// Tüm bildirimleri okundu yap
Future<void> markAllNotificationsRead(String userId) async {
  final snap = await _firestore
      .collection('notifications')
      .where('recipientId', isEqualTo: userId)
      .where('isRead', isEqualTo: false)
      .get();
  final batch = _firestore.batch();
  for (final doc in snap.docs) {
    batch.update(doc.reference, {'isRead': true});
  }
  await batch.commit();
}
```

**Adım 3 — likePost, unfollowUser, addComment metodlarına `_createNotification` çağrısı ekle:**
```dart
// likePost içinde — batch.commit() sonrası:
final postDoc = await _firestore.collection('posts').doc(postId).get();
final postOwnerId = postDoc.data()?['userId'] as String?;
if (postOwnerId != null) {
  await _createNotification(recipientId: postOwnerId, senderId: userId, type: 'like', postId: postId);
}

// followUser içinde — transaction sonrası:
await _createNotification(recipientId: followingId, senderId: followerId, type: 'follow');

// addComment içinde — batch.commit() sonrası:
final postDoc = await _firestore.collection('posts').doc(postId).get();
final postOwnerId = postDoc.data()?['userId'] as String?;
if (postOwnerId != null) {
  await _createNotification(recipientId: postOwnerId, senderId: userId, type: 'comment', postId: postId, commentText: text);
}
```

**Adım 4 — ActivityPage'i yazıcı:**
```dart
class ActivityPage extends StatelessWidget {
  // StreamBuilder<List<Map>> ile notifications'ı dinle
  // Her bildirim için:
  //   - senderId'den kullanıcı bilgisi çek (FutureBuilder veya cache)
  //   - type'a göre ikon ve metin göster
  //   - isRead == false ise farklı arka plan rengi
  //   - onTap: markNotificationRead + ilgili sayfaya git (postId varsa PostDetailPage)
  // AppBar'a "Tümünü okundu say" butonu ekle
}
```

---

### GÖREV 3.2 — ReelsPage Uygulanmalı
**Dosya:** `lib/features/reels/presentation/pages/reels_page.dart`

**Mevcut durum:** Container içinde sadece "Reels UI" yazısı.

**Uygulama Planı:**

**Adım 1 — PostModel zaten `mediaType` alanına sahip.** Video postları `mediaType == 'video'` olarak işaretlenmiş.

**Adım 2 — DatabaseService'e reels sorgusu ekle:**
```dart
Future<List<PostModel>> getReelsPosts({DocumentSnapshot? lastDocument, int limit = 10}) async {
  Query query = _firestore
      .collection('posts')
      .where('mediaType', isEqualTo: 'video')
      .orderBy('createdAt', descending: true)
      .limit(limit);
  if (lastDocument != null) query = query.startAfterDocument(lastDocument);
  final snap = await query.get();
  return snap.docs.map((d) => PostModel.fromDocument(d)).toList();
}
```

**Adım 3 — ReelsPage UI:**
```dart
class ReelsPage extends StatefulWidget {
  // PageView.builder ile dikey kaydırma
  // Her sayfa: VideoPlayerWidget (video_player paketi zaten kurulu)
  // Sağ yan butonlar: beğeni, yorum, kaydet, paylaş
  // Alt bölge: kullanıcı adı, caption, ses ikonu
  // Preload: önceki ve sonraki video için VideoPlayerController hazır tut
  // Lazy load: scroll sona yaklaştığında getReelsPosts() çağır
}
```

**Önemli:** `video_player` paketi `pubspec.yaml`'da zaten mevcut.

---

## BÖLÜM 4 — GÜVENLİK VE KÜÇÜK EKSİKLER

### GÖREV 4.1 — Firestore Security Rules Düzenlenmeli
**Dosya:** `firestore.rules` (henüz proje dizininde yok, oluşturulmalı)

**Mevcut durum:** Firebase Console'daki kural bilinmiyor — muhtemelen test modunda (herkes okuyup yazabilir).

**Hedef kurallar:**
```
// notifications — sadece recipientId == request.auth.uid
// likes — sadece userId == request.auth.uid
// follows — sadece followerId == request.auth.uid
// blocks — sadece blockerId == request.auth.uid
// saves — sadece userId == request.auth.uid
// users — okuma herkese açık, yazma sadece kendi uid'si
// posts — okuma herkese açık, yazma sadece userId == auth.uid
// dm_threads — sadece participants arrayContains(auth.uid)
// dm_threads/messages — sadece parent thread participants
// admin/developer işlemleri — sadece role kontrol
```

---

### GÖREV 4.2 — Firebase Storage Rules Düzenlenmeli
**Dosya:** `storage.rules` (proje dizininde mevcut ama içeriği kontrol edilmeli)

**Hedef:**
```
// profile_images/{userId}/ — sadece userId == auth.uid yazabilir
// posts/{userId}/ — sadece userId == auth.uid yazabilir
// stories/{userId}/ — sadece userId == auth.uid yazabilir
// Dosya boyutu: resim max 10MB, video max 100MB
```

---

### GÖREV 4.3 — Firestore Composite Index'ler Oluşturulmalı
Firebase Console → Firestore → Indexes sekmesinden aşağıdaki index'ler eklenmeli:

| Koleksiyon | Alan 1 | Yön 1 | Alan 2 | Yön 2 |
|---|---|---|---|---|
| `stories` | `userId` | ASC | `expiresAt` | ASC |
| `posts` | `userId` | ASC | `createdAt` | DESC |
| `posts` | `mediaType` | ASC | `createdAt` | DESC |
| `notifications` | `recipientId` | ASC | `createdAt` | DESC |
| `notifications` | `recipientId` | ASC | `isRead` | ASC |
| `saves` | `userId` | ASC | `createdAt` | DESC |
| `likes` | `userId` | ASC | `createdAt` | DESC |
| `comments` | `userId` | ASC | `createdAt` | DESC |

---

### GÖREV 4.4 — Yorum Sayacı Tutarsızlık Koruması
**Dosya:** `lib/services/database_service.dart`

**Problem:** `deleteComment` post sahibinin postunu silerken `commentCount` zaten 0 olabilir, negatife düşebilir.

**Çözüm:**
```dart
// deleteComment içindeki batch.update satırını güncelle:
// Minimum 0 garantisi için transaction kullan:
await _firestore.runTransaction((transaction) async {
  final postRef = _firestore.collection('posts').doc(postId);
  final postSnap = await transaction.get(postRef);
  final currentCount = (postSnap.data()?['commentCount'] as int?) ?? 0;
  transaction.delete(_firestore.collection('comments').doc(commentId));
  transaction.update(postRef, {'commentCount': currentCount > 0 ? FieldValue.increment(-1) : 0});
});
```

---

## BÖLÜM 5 — KALİTE VE UX İYİLEŞTİRMELER

### GÖREV 5.1 — PostCard'a "Gönderiyi Düzenle" Seçeneği Eklenmeli
**Dosya:** `lib/features/feed/presentation/widgets/post_card.dart`
**İlgili:** `DatabaseService.updatePostCaption()` zaten mevcut ama UI'dan erişilemiyor.

**Plan:** Post kartındaki 3 noktalı menüye "Düzenle" seçeneği ekle → TextField dialog aç → `updatePostCaption()` çağır.

---

### GÖREV 5.2 — Story İzleme Sayacı
**Dosya:** `lib/services/database_service.dart`

**Mevcut durum:** Story dokümanında `viewCount: 0` alanı var ama hiçbir yerde artırılmıyor.

**Plan:** `story_viewer_page.dart`'ta story açıldığında:
```dart
await _firestore.collection('stories').doc(storyId).update({
  'viewCount': FieldValue.increment(1),
  'viewedBy': FieldValue.arrayUnion([currentUserId]),
});
```

---

### GÖREV 5.3 — DM'de Okunmamış Mesaj Sayacı Badge
**Dosya:** `lib/shared/widgets/bottom_nav_bar.dart`

**Mevcut durum:** DM için navigasyon yok (sadece profil sayfasında DM butonu var).

**Plan:**
- Alt navigasyona DM ikonu ekle (ya da mevcut Activity ikonuna badge ekle)
- `dm_threads`'deki `unreadCount[currentUserId]` toplamını stream ile hesapla
- `Badge` widget ile göster

---

### GÖREV 5.4 — Image Loading Hata Durumu
**Dosya:** Birden fazla sayfa

**Problem:** `CachedNetworkImage` hata durumunda boş alan gösteriyor, kullanıcıya geri bildirim yok.

**Çözüm:**
```dart
CachedNetworkImage(
  imageUrl: url,
  errorWidget: (ctx, url, err) => const Icon(Icons.broken_image, color: Colors.grey),
  placeholder: (ctx, url) => const Center(child: CircularProgressIndicator(strokeWidth: 1)),
)
```

---

## BÖLÜM 6 — FIREBASE MESSAGING (PUSH BİLDİRİM)

### GÖREV 6.1 — FCM Token Yönetimi
**Dosya (yeni oluşturulacak):** `lib/services/notification_service.dart`

**Paket:** `firebase_messaging: ^15.1.5` zaten kurulu.

**Plan:**
```dart
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> initialize() async {
    // İzin iste (iOS + Android 13+)
    await _messaging.requestPermission();

    // Token'ı al ve Firestore'daki user dokümanına kaydet
    final token = await _messaging.getToken();
    if (token != null) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await _firestore.collection('users').doc(uid).update({'fcmToken': token});
      }
    }

    // Token yenilenince güncelle
    _messaging.onTokenRefresh.listen((newToken) async {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await _firestore.collection('users').doc(uid).update({'fcmToken': newToken});
      }
    });

    // Foreground mesaj dinle
    FirebaseMessaging.onMessage.listen((message) {
      // SnackBar veya overlay ile göster
    });
  }
}
```

**main.dart'a eklenecek:** `await NotificationService().initialize();`

**Not:** Gerçek push bildirim göndermek için Firebase Cloud Functions veya sunucu taraflı FCM API gerekli. Bu aşamada sadece token kaydetme yeterli.

---

## UYGULAMA SIRASI (AGENT İÇİN ÖNERİLEN)

```
Aşama 1 (Kritik Buglar):
  ✅ GÖREV 1.1 — likePost/unlikePost atomic
  ✅ GÖREV 1.2 — addComment/deleteComment atomic
  ✅ GÖREV 1.3 — blockUser takip kaldırma
  ✅ GÖREV 1.4 — deleteUserData DM silme
  ✅ GÖREV 1.5 — deleteUserData çift silme

Aşama 2 (Optimizasyon):
  ✅ GÖREV 2.1 — getActiveStories sunucu filtre
  ✅ GÖREV 2.2 — getUserPosts sunucu sıralama
  ✅ GÖREV 2.3 — getExplorePosts pagination
  ✅ GÖREV 2.4 — getFeedPosts maliyet azaltma
  ✅ GÖREV 2.5 — _syncFollowCounters kaldır

Aşama 3 (Eksik Sayfalar):
  ✅ GÖREV 3.1 — ActivityPage Firebase entegrasyonu
  ✅ GÖREV 3.2 — ReelsPage uygulaması

Aşama 4 (Güvenlik):
  ✅ GÖREV 4.1 — Firestore rules
  ✅ GÖREV 4.2 — Storage rules
  ✅ GÖREV 4.3 — Composite index'ler

Aşama 5 (UX):
  ✅ GÖREV 5.1 — PostCard düzenleme
  ✅ GÖREV 5.2 — Story görüntülenme sayacı
  ✅ GÖREV 5.3 — DM badge
  ✅ GÖREV 5.4 — Image hata durumu

Aşama 6 (Push Bildirim):
  ✅ GÖREV 6.1 — FCM token yönetimi
```

---

## ÖNEMLİ NOTLAR (AGENT CONTEXT)

1. **Firestore batch limit:** Tek bir `WriteBatch`'e maksimum 500 operasyon girilebilir. Toplu işlemlerde `batchLimit = 499` kullan.
2. **Firestore transaction:** `runTransaction` içinde okuma önce, yazma sonra yapılmalı.
3. **Stream subscription leak:** Sayfa `dispose()` edildiğinde tüm stream subscription'lar iptal edilmeli. `StreamSubscription` değişkenlerine kaydet.
4. **mounted check:** Her `setState` çağrısı öncesi `if (mounted)` kontrolü yapılmalı.
5. **DatabaseService singleton değil:** Her widget'ta `DatabaseService()` çağrılıyor. Büyük projede injection pattern'e geçilebilir ama şu an fonksiyonel.
6. **Hardcoded admin email:** `AuthService._adminEmails` listesinde `bilalizzettin05@gmail.com` var. Production'da Firestore'daki role field'ına taşınmalı.
7. **Video player:** `video_player` paketi kurulu. Android'de `AndroidManifest.xml`'de `android:usesCleartextTraffic="true"` ekli olduğundan emin ol.
8. **pubspec.yaml SDK constraint:** `sdk: ^3.11.0` — Dart 3.11 veya üzeri gerekiyor.

---

*Plan oluşturulma tarihi: 25 Şubat 2026*
*Proje durumu: Fonksiyonel ama production-ready değil*
*Tahmini toplam iş: ~40-60 saat (bir AI agent için ~8-12 saat)*
