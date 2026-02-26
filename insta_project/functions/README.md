# Cloud Functions

Bu klasör, story'leri 24 saat sonunda otomatik temizleyen scheduled function içerir.

## Kurulum

```bash
cd functions
npm install
```

## Deploy

```bash
firebase deploy --only functions
```

## Function

- `cleanupExpiredStories`:
  - Her 15 dakikada bir çalışır.
  - `stories` koleksiyonunda `expiresAt <= now` olan dökümanları siler.
  - İlgili Storage dosyalarını `stories/{userId}/{storyId}/` prefix'inden temizler.
