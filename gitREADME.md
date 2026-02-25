# YZL321 Mobil Uygulama Projesi - Git & GitHub Başlangıç Rehberi

Bu doküman, proje klasörünü Git ile yönetmek ve GitHub üzerinden arkadaşınla ortak çalışmak için temel adımları içerir.

## 1) Git Nedir, Neden Kullanırız?

- Kod değişikliklerini takip ederiz (kim, neyi, ne zaman değiştirdi).
- Eski sürümlere dönebiliriz.
- Aynı proje üzerinde birden fazla kişi çakışmadan çalışabilir.
- GitHub üzerinden merkezi bir depo ile iş akışı yönetilir.

---

## 2) Git Kurulumu

## macOS

Seçenek 1 (önerilen, Homebrew varsa):

```bash
brew install git
```

Seçenek 2:

```bash
xcode-select --install
```

Kurulumu doğrula:

```bash
git --version
```

## Windows

- https://git-scm.com/download/win adresinden indirip kur.
- Kurulumdan sonra terminalde kontrol et:

```bash
git --version
```

## Linux (Ubuntu/Debian)

```bash
sudo apt update
sudo apt install git -y
git --version
```

---

## 3) Git İlk Ayarlar (Bir Kez Yapılır)

```bash
git config --global user.name "Ad Soyad"
git config --global user.email "mail@example.com"
git config --global init.defaultBranch main
```

Kontrol:

```bash
git config --list
```

---

## 4) Bu Klasörü Git Deposuna Çevirme

Bu README dosyasının olduğu klasörde terminal aç:

```bash
cd /Users/bilalizzettin/VSCODE/YZL321
git init
git status
```

---

## 5) GitHub'da Repo Açma ve Bağlama

1. GitHub'da yeni bir repository oluştur (örnek isim: `YZL321-mobile-app`).
2. README ekleme seçeneğini kapalı tutabilirsin (çakışma olmaması için).
3. Yerel klasörü uzak repoya bağla:

```bash
git remote add origin https://github.com/KULLANICI_ADIN/YZL321-mobile-app.git
git remote -v
```

> SSH kullanmak istersen `https` yerine `git@github.com:KULLANICI_ADIN/YZL321-mobile-app.git` kullanabilirsin.

---

## 6) İlk Commit ve Push

```bash
git add .
git commit -m "chore: proje başlangıcı ve README eklendi"
git push -u origin main
```

Artık GitHub'da dosyaların görünecek.

---

## 7) Günlük Çalışma Akışı (Önerilen)

Her çalışma gününde temel döngü:

```bash
git pull origin main
# kod yaz
git add .
git commit -m "feat: giriş ekranı eklendi"
git push
```

Takım çalışması için daha sağlıklı yöntem (branch + pull request):

```bash
git checkout -b feature/login-screen
# kod yaz
git add .
git commit -m "feat: login screen UI"
git push -u origin feature/login-screen
```

Sonra GitHub'dan Pull Request açıp `main` branch'ine birleştir.

---

## 8) Commit Mesajı Yazım Önerisi

Kısa ve anlamlı yaz:

- `feat:` yeni özellik
- `fix:` hata düzeltme
- `docs:` dokümantasyon
- `refactor:` davranışı değiştirmeden kod iyileştirme
- `chore:` bakım/altyapı işleri

Örnekler:

- `feat: kullanıcı kayıt formu eklendi`
- `fix: buton tıklama hatası düzeltildi`
- `docs: kurulum adımları güncellendi`

---

## 9) Faydalı Temel Komutlar

```bash
git status           # değişiklik durumu
git log --oneline    # commit geçmişi
git diff             # commit öncesi fark
git branch           # local branch listesi
git checkout main    # main branch'e geç
git pull             # uzak değişiklikleri al
git push             # commitleri gönder
```

---

## 10) Çakışma (Merge Conflict) Olursa

1. `git pull` sonrası çakışan dosyayı aç.
2. `<<<<<<<`, `=======`, `>>>>>>>` bloklarını düzenle.
3. Doğru kodu bırak, işaretleri sil.
4. Sonra:

```bash
git add .
git commit -m "fix: merge conflict çözüldü"
git push
```

---

## 11) Önerilen Takım Kuralları

- `main` branch'ine doğrudan büyük değişiklik atma, branch + PR kullan.
- Her commit tek bir amaca odaklansın.
- Sık commit at, büyük commitlerden kaçın.
- Push etmeden önce projeyi lokal çalıştırıp kontrol et.
- Repo içinde şifre/API key tutma (`.env` dosyalarını `.gitignore` ile dışla).

---

## 12) Hızlı Başlangıç Özeti

```bash
cd /Users/bilalizzettin/VSCODE/YZL321
git init
git add .
git commit -m "chore: initial commit"
git remote add origin https://github.com/KULLANICI_ADIN/YZL321-mobile-app.git
git branch -M main
git push -u origin main
```

Bu adımlarla proje GitHub'a yüklenmiş olur ve ekipçe düzenli şekilde yönetebilirsiniz.
