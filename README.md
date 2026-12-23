# Efsana101

İki rafta toplam 30 yuva var. Taşları kendin diz. Yalnızca kendi oluşturduğun gruplar sayılır. İstediğin taşları seçip **Per yap** veya **Çift yap** ile ayrı gruplar oluşturabilirsin. Özel grubu kaldırmak için üzerine dokun. **Per aç** ya da **Çift aç** ile onayladığında gruplar aynı şekilde masaya yerleşir.

Flutter 3.29.3 ve Android SDK 35 ile yatay oynanan, klasik Okey ve 101 Okey.

- Botlarla çevrimdışı oyna veya hesabınla Çok oyunculu bölümüne gir. Hemen oyna uygun bir masaya yerleştirir. Salon seç ile masaları inceleyebilir, Masa kur ile herkese açık, şifreli veya davetli masa oluşturabilirsin.
- Tekli veya eşli oynayabilir, 1, 3, 5, 7 veya 11 el ve 15, 30 veya 45 saniye seçebilirsin. Katlamalı 101 masalarında sonraki açılışın önceki açılışı geçmesi gerekir. Eşler karşılıklı oturur. Maçın sonunda en düşük toplam puan kazanır. Takımın net ödülü iki oyuncu arasında paylaşılır.
- Arkadaşlar bölümünde oyuncu ara, davet gönder veya sekiz haneli masa koduyla katıl. Masanın sahibi sohbeti kapatabilir. Sıralamalar haftalık ve aylık galibiyetleri gösterir.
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

Node 24 kullanılır. Cloudflare Durable Object başına tek masa vardır. Sunucu hamleyi, taş sahipliğini, el sırasını ve revizyonu doğrular. Durum her oyuncuya özel filtrelenir. Dağıtım öncesinde engine.js yeniden üretilmelidir. Çok oyunculu Worker yapılandırması server/arena/wrangler.jsonc dosyasındadır.

Sunucu süre dolduğunda hamleyi tamamlar. Dört tur üst üste süre aşımında maç iptal edilir. WebSocket bildirimi kesilirse uygulama sunucudan güncel durumu sorgular. Sesli sohbet ve turnuva sistemi yoktur.

[Geliştirme kaynakları, beceriler ve doğrulama](docs/arastirma.md)

## Giriş ve profil

Misafir girişi çevrimdışı çalışır. Hesap oluşturduğunda verilen özel anahtarın bir kopyasını güvenli bir yerde sakla. Anahtara sahip olan kişi hesabını kullanabilir. Başka cihazda giriş için bu anahtarı kullan. Anahtarı ve kayıtlı oturumunu kaybedersen hesap kurtarma yapılamaz.

Profil adı ve avatar, sedir-okey-login Worker üzerinde saklanır. Masa sunucusu bundan bağımsızdır. Bot jetonları ve masa rengi cihazda profil bazında saklanır. Çevrimiçi çipler sunucuda tutulur. Misafir eski cihaz bakiyesini kullanır. Android 6 ve sonrasında oturum anahtarı Android Keystore ile şifrelenir. Çıkış yapmak cihazda kayıtlı anahtarı siler.

Profil hizmetinin testleri için `node server/accounts/test.mjs`, uygulamanın tüm testleri için `bash tool/verify.sh` çalıştır.

## Çok oyunculu ve yönetim

Çok oyunculu ve Arkadaşlarla modlarında oturum gereklidir. Bot jetonları çevrimiçi çip yerine geçmez. Yeni çevrimiçi hesap sıfır çiple başlar. Çip al ekranından tek bir bekleyen talep oluşturulabilir. Yönetim panelinde onaylandığında sunucu bakiyeye bir kere ekler. Çipler oyun içindir. Uygulama ödeme almaz ve nakde çevirme işlemi yapmaz.

[Web yönetim paneli](https://sedir-okey-arena.y7923934.workers.dev/) ilk kurulumda tek kullanımlık anahtarı doğrular. Panelin ürettiği yeni yönetici anahtarını etkinleştirmeden önce parola yöneticine kaydet. Kurulum anahtarını koda veya APK'ya ekleme. Cloudflare'da ilk kurulum için SETUP_HASH (SHA-256 özeti) ve SETUP_UNTIL (milisaniye) gerekir. İlk etkinleştirmeden sonra kurulum anahtarı geçersizdir. Yönetici çıkışı sayfadaki oturumu kapatır.

Her dört kişilik çevrimiçi masa için giriş ve kesinti oranları oluşturulma anında sabitlenir. Varsayılan 100 çip girişte 400 çipten önce %5 masa, kalan 380 çipten %5 kazanan kesintisi düşer. Kazanana 361 çip aktarılır. Beklerken kesinti yapılmaz. 35 saniye bağlantısı kesilen oyuncu bekleme listesinden çıkar. Başlamış elde lobiye dönülüp Masaya dön seçilebilir. Beraberlikte, yönetici masayı kapattığında veya art arda dört süre aşımında girişler iade edilir. Yönetim panelindeki oranlar tam sayıdır. Sıfır oran kesintiyi kapatır.

Hizmet server/arena/wrangler.jsonc ile tanımlıdır. Kimlik doğrulama mevcut Profile nesnesiyle, bakiye ve masa değişiklikleri tek Arena nesnesinde atomik işlemlerle yürütülür. Güncel oyun motoru için önce dart compile js -O2 server/bridge.dart -o server/engine.js çalıştır. Maç durumu masa başına ayrı bir Match nesnesinde saklanır. Panelde salon girişini ve iki kesintiyi ayarlayabilir, çip hareketlerini ve şikâyetleri inceleyebilirsin. Gelir dönemleri UTC esaslıdır. Kullanıcı dizini ve sıralama en fazla 500 kullanıcı kaydını tarar.

Tüm testler için `bash tool/verify.sh`, Linux yazılım çizimiyle sürükleme ölçümü için ardından `bash tool/fps.sh` çalıştır. Android yayın derlemesi için `flutter build apk --release` kullan. Depodaki yapılandırma test imzası kullanır.
