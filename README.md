# Sedir Okey

İki rafta toplam 30 yuva var. Taşları kendin diz. Yalnızca kendi oluşturduğun gruplar sayılır. İstediğin taşları seçip **Per yap** veya **Çift yap** ile ayrı gruplar oluşturabilirsin. Özel grubu kaldırmak için üzerine dokun. **Per aç** ya da **Çift aç** ile onayladığında gruplar aynı şekilde masaya yerleşir.

Flutter 3.29.3 ve Android SDK 35 ile yatay oynanan, tek ellik Okey.

- Botlarla anında başla veya Arkadaşlarla bölümünden masa kur. Diğer üç oyuncu sekiz haneli kodu girer. Aynı cihazda son masaya aynı kodla dönülebilir. Odalar kurulduktan iki saat sonra silinir.
- Dağıtan ilk taşı atar. Sonraki oyuncu ortadan veya soldan çeker. Taşa dokunarak seç, sağ kutuya sürükleyerek at. İki rafta taşların yerleri değiştirilebilir.
- Klasikte son taşı atınca dört renkli gruplar, aynı renk sıralar veya yedi çift otomatik denetlenir. 12-13-1 kabul edilir.
- 101 için her peri ayrı oluşturup Per aç düğmesine bas veya beş çiftle aç. Açmadan soldan aldıysan o taşı kullan ya da iade et. İşle seçilen taşı ilk uygun pere ekler. 13'ten sonra 1 gelmez.
- 101’de deste biterse tek başına en düşük puana sahip oyuncu kazanır. En düşük puan eşitse el berabere biter. Açmayan 202, açan kalan sayıların toplamını alır. Elde okey 101 puandır. Çift açanın cezası iki katına çıkar. Bitiren −101 alır. Okey atarak bitiş tüm puanları ikiye katlar.
- Cihazdaki 1000 sanal jetonla başlanır. Kazanana 75 eklenir, kaybedenden en çok 25 düşülür. Jetonlar gerçek değer taşımaz ve sunucuda tutulmaz.

## Doğrulama

```sh
flutter pub get
flutter analyze
flutter test
dart compile js -O2 server/bridge.dart -o server/engine.js
node server/test.mjs
flutter build apk --debug
```

Node 24 kullanılır. Cloudflare Durable Object başına tek masa vardır. Sunucu hamleyi, taş sahipliğini, el sırasını ve revizyonu doğrular. Durum her oyuncuya özel filtrelenir. Dağıtım öncesinde engine.js yeniden üretilmelidir. Worker yapılandırması server/wrangler.jsonc dosyasındadır.

Kapsam dışında kalanlar arasında katlamalı ve eşli masalar, okeyi masadan geri alma, turnuva ceza puanları, çevrimiçi terk eden oyuncuyu botla değiştirme ve hesap tabanlı cüzdan vardır.

[Geliştirme kaynakları, beceriler ve doğrulama](docs/arastirma.md)

## Giriş ve profil

Misafir girişi çevrimdışı çalışır. Hesap oluşturduğunda verilen özel anahtarın bir kopyasını güvenli bir yerde sakla. Anahtara sahip olan kişi hesabını kullanabilir. Başka cihazda giriş için bu anahtarı kullan. Anahtarı ve kayıtlı oturumunu kaybedersen hesap kurtarma yapılamaz.

Profil adı ve avatar, sedir-okey-login Worker üzerinde saklanır. Masa sunucusu bundan bağımsızdır. Jetonlar, masa rengi ve son masa bilgileri cihazda profil bazında saklanır. Misafir eski cihaz bakiyesini kullanır. Android 6 ve sonrasında oturum anahtarı Android Keystore ile şifrelenir. Çıkış yapmak cihazda kayıtlı anahtarı siler.

Profil hizmetinin testleri için `node server/accounts/test.mjs`, uygulamanın tüm testleri için `bash tool/verify.sh` çalıştır.
