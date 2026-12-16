# Okey 3D & 101 Okey (Android APK + Çok Oyunculu Sunucu + Admin Paneli)

Klasik Okey ve 101 Okey modlarına sahip, gerçekçi 3D WebGL (Three.js) masa/ıstaka/taş tasarımlı, botlara karşı ve çok oyunculu oynanabilen, yetkili Admin çip yükleme ve masa komisyonu (%) yönetimli Android oyunu.

## Özellikler
- **Klasik Okey & 101 Okey**:
  - Klasik Okey: 14 taş, Gösterge/Okey, 7 Çift (x2), Okey atarak bitme, otomatik Seri/Çift dizme.
  - 101 Okey: 21 taş, Katlamalı/Katlamasız, Tekli ve Eşli (2v2), 101 puan / 5 çift el açma, masadaki ellere **İşlek Taş** ekleme.
- **Gerçekçi 3D Tasarım & Animasyonlar**:
  - Maun/ceviz çerçeveli yeşil çuha masa, 2 katlı eğimli ahşap ıstaka, pahlı melamin 3D taşlar, 3D pot çipleri, taş çekme/atma/çevirme animasyonları, 3D sürükle-bırak ve Web Audio taş sesleri + Android titreşim.
- **Katı Çok Oyunculu Kuralı**:
  - Çok oyunculu masalar **4 oyuncu tamamlanmadan başlamaz** (bot doldurulmaz).
  - **Bot Modu** ayrı olarak 3 akıllı yapay zeka bota karşı oynanır.
- **Çip Ekonomisi & Yetkili Admin Paneli**:
  - Yeni hesaplar **0 çip** ile başlar; çip sadece **Admin** hesabından yüklenir.
  - Yetersiz çipi olan kullanıcılar masalara giriş yapamaz.
  - Admin, uygulama içindeki **Admin Paneli** üzerinden kullanıcılara çip yükler/düşer, masa **komisyon oranını (%0-%50)** ve masa bahis/minimum çip limitlerini belirler.

---

## 1. GitHub Üzerinden Hazır APK Alma (Bilgisayara Kurulum Yapmadan)
1. Bu klasörü (`okey-3d-android`) GitHub'daki deponuza yükleyin (veya depo bağlantısını/token'ı paylaşın).
2. GitHub'da deponuzun **Actions** sekmesine girin.
3. **"Build Okey 3D Android APK"** iş akışı otomatik çalışacaktır (isterseniz *Run workflow* ile tetikleyin).
4. İşlem bitince (~1-2 dakika) sayfanın altındaki **Artifacts** bölümünden **`Okey3D-Android-APK`** dosyasını indirip Android telefonunuza kurabilirsiniz.

## 2. Oyun Sunucusunu (Backend) Yayınlama
Çok oyunculu masalar, çip bakiyeleri ve Admin kontrolü için `server/` klasörü buluta (ör. **Render.com** ücretsiz plan) 1 dakikada kurulabilir:
1. [Render.com](https://render.com) üzerinde **New + -> Web Service** seçip aynı GitHub deponuzu bağlayın.
2. `Root Directory`: `server` | `Build Command`: `npm install` | `Start Command`: `npm start`
3. Ortam değişkenleri (Environment Variables):
   - `ADMIN_USERNAME`: `admin`
   - `ADMIN_PASSWORD`: Güçlü bir şifre belirleyin (varsayılan: `OkeyAdmin2026!`)
   - `JWT_SECRET`: Rastgele uzun bir metin
4. Render'ın verdiği `https://...onrender.com` adresini Android uygulamasının giriş ekranındaki **"Sunucu Adresini Ayarla"** kısmına yazıp kaydedin.

## 3. Varsayılan Admin Girişi
- **Kullanıcı Adı:** `admin`
- **Şifre:** `OkeyAdmin2026!` (Sunucu ortam değişkeninden değiştirilebilir)
