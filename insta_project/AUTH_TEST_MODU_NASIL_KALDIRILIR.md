# 🔄 Auth Test Modundan Ana Projeye Dönüş

## 📝 Mevcut Durum
Şu anda **AUTH TEST MODU** aktif - sadece authentication arayüzleri (Login, Signup, Forgot Password) test ediliyor.

## 🎯 Ana Projeye (Instagram UI) Dönmek İçin

Tüm değişiklikler `============= AUTH TEST MODU =============` etiketleri ile işaretlendi.

### Adım 1️⃣: main.dart'ı Düzenle

**Dosya:** `lib/main.dart`

```dart
// ŞU SATIRLARI KALDIR VEYA YORUM SATIRI YAP:
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
runApp(const AuthTestApp());
class AuthTestApp extends StatelessWidget { ... }

// ŞU SATIRLARI AKTİF ET (yorum satırından çıkar):
import 'app.dart';
runApp(const App());
```

### Adım 2️⃣: login_screen.dart'ı Düzenle

**Dosya:** `lib/screens/auth/login_screen.dart`

```dart
// ŞU SATIRI KALDIR:
import '../home/home_screen.dart';

// ŞU KODU KALDIR (başarılı girişten sonraki navigation):
if (mounted) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (context) => const HomeScreen()),
  );
}
```

### Adım 3️⃣: signup_screen.dart'ı Düzenle

**Dosya:** `lib/screens/auth/signup_screen.dart`

```dart
// ŞU SATIRI KALDIR:
import '../home/home_screen.dart';

// ŞU KODU KALDIR (başarılı kayıttan sonraki navigation):
if (mounted) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (context) => const HomeScreen()),
  );
}
```

### Adım 4️⃣: home_screen.dart'ı Düzenle

**Dosya:** `lib/screens/home/home_screen.dart`

```dart
// ŞU SATIRI KALDIR:
import '../auth/login_screen.dart';

// ŞU KODU KALDIR (logout'tan sonraki navigation):
if (context.mounted) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (context) => const LoginScreen()),
  );
}
```

### Adım 5️⃣: app.dart'ı Düzenle

**Dosya:** `lib/app.dart`

```dart
// ŞU SATIRI AKTİF ET:
import 'core/auth/auth_gate.dart';

// home değerini değiştir:
home: const AuthGate(),  // Bu satırı aktif et
// home: const MainShell(), // Bu satırı kaldır veya yorum yap
```

---

## ✅ Sonuç

Ana projeye döndüğünde:
- ✅ Uygulama **AuthGate** ile başlar
- ✅ Kullanıcı giriş yapmamışsa → **LoginScreen**
- ✅ Kullanıcı giriş yapmışsa → **MainShell** (Instagram UI)
- ✅ Logout yapınca otomatik **LoginScreen**'e döner
- ✅ Kayıt/Giriş başarılı olunca otomatik **MainShell**'e yönlendirilir

---

## 🔍 Tüm Etiketleri Bul

VS Code'da **Ctrl+Shift+F** (Windows) veya **Cmd+Shift+F** (Mac) ile şunu ara:

```
AUTH TEST MODU
```

Bu etiketli tüm kodları göreceksiniz.

---

## ⚡ Hızlı Komut

Tüm etiketli satırları otomatik sil (terminal):

```bash
# Linux/Mac
find lib -name "*.dart" -exec sed -i '/AUTH TEST MODU/d' {} \;

# Windows (PowerShell)
Get-ChildItem -Path lib -Filter *.dart -Recurse | ForEach-Object {
    (Get-Content $_.FullName) | Where-Object { $_ -notmatch 'AUTH TEST MODU' } | Set-Content $_.FullName
}
```

**DİKKAT:** Bu komut tüm etiketleri siler, manuel kontrol tercih edilir!

---

## 📞 Destek

Sorun yaşarsan:
1. Git ile önceki commit'e dön: `git checkout HEAD~1`
2. Veya etiketli satırları manuel sil
