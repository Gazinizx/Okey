---
name: sedir-okey
description: Sedir Okey için Flutter masa düzeni, elle per oluşturma, oyun kuralları, botlar veya çevrimiçi hamle doğrulaması üzerinde çalışırken kullan.
---

# Sedir Okey

1. İlgili akışı belirle. lib/main.dart masa ve kullanıcı etkileşimini, lib/turn.dart arka planda bot ve bitiş hesaplamalarını, lib/rules.dart doğrulamayı içerir. server/bridge.dart aynı motoru Worker için derler. server/worker.js yalnızca oyuncuya ait görünümü iletir.
2. Bir kuralı değiştirmeden önce klasik ve 101 farklarını docs/arastirma.md ve README.md üzerinden doğrula. Ev kurallarını açıkça tanımla.
3. Bir hatayı önce testte yeniden üret. Aynı yüzün iki fiziksel kopyasını, okeyi ve sahte okeyi ayrı tut. Oyuncu kendi taşlarını dizer ve her peri ayrı kaydeder. Taslaklar yalnızca elde görünür. Geçersiz hamle el, deste, per, sıra ve revizyonu değiştirmemeli.
4. Masa değişikliğinde küçük yatay telefon, geniş telefon ve tablet testlerini çalıştır. Seçme, sürükleme, per onayı, zarif hata geri bildirimi ve oyundan çıkış akışlarını denetle. Profil ölçümlerinde Flutter'ın gerçek cihaz yönergelerini kullan.
5. Proje kökünde flutter pub get ve bash tool/verify.sh çalıştır. Hızlı yerel kontrol için bash tool/verify.sh 2 kullanılabilir. Tam test 100 klasik ve 100 adet 101 eli oynatır. Fark çıkarsa mod, seed ve hamle sırasından başla. Sunucu testleri yereldir.
6. Android teslimatında flutter build apk --debug çalıştır, imzayı ve paket sürümünü kontrol et. CI sonucunu ve varsa indirme bağlantısını doğrula. Derleme, cihaz testi ve canlı dağıtım sonuçlarını ayrı bildir.
