# Efsane101

İki rafta toplam 32 yuva var. Taşları kendin diz. Perleri aynı rafta en az bir boşlukla ayır. Geçerli perlerin altı hemen çizilir. Per sayısı, toplam puan ve çift sayısı ıstakanın üstünde görünür. Grubun bir taşına dokunarak tamamını seçebilirsin. Oyun taşları dizmez veya bitişik perleri bölmez. Yalnızca kendi oluşturduğun gruplar sayılır. İstediğin taşları seçip **Per yap** veya **Çift yap** ile ayrı gruplar oluşturabilirsin. Özel grubu kaldırmak için üzerine dokun. **Per aç** ya da **Çift aç** ile onayladığında gruplar aynı şekilde masaya yerleşir.

Flutter 3.29.3 ve Android SDK 35 ile yatay oynanan, klasik Okey ve 101 Okey.

- Botlarla çevrimdışı oyna veya hesabınla Çok oyunculu bölümüne gir. Hemen oyna uygun bir masaya yerleştirir. Salon seç ile masaları inceleyebilir, Masa kur ile herkese açık, şifreli veya davetli masa oluşturabilirsin.
- Tekli veya eşli oynayabilir, 1, 3, 5, 7 veya 11 el ve 15, 30 veya 45 saniye seçebilirsin. Katlamalı 101 masalarında sonraki açılışın önceki açılışı geçmesi gerekir. Eşler karşılıklı oturur. Maçın sonunda en düşük toplam puan kazanır. Takımın net ödülü iki oyuncu arasında paylaşılır.
- Arkadaşlar bölümünde oyuncu ara, davet gönder veya sekiz haneli masa koduyla katıl. Masanın sahibi sohbeti kapatabilir. Sıralamalar haftalık ve aylık galibiyetleri gösterir.
- Dağıtan ilk taşı atar. Sonraki oyuncu ortadan veya soldan çeker. Taşa dokunarak seç, sağ kutuya sürükleyerek at. İki rafta taşların yerleri değiştirilebilir.
- Klasikte son taşı atınca dört renkli gruplar, aynı renk sıralar veya yedi çift otomatik denetlenir. 12-13-1 kabul edilir.
- 101 için her peri ayrı oluşturup Per aç düğmesine bas veya beş çiftle aç. Soldan aldığın taşı açarken veya işlerken kullan ya da iade et. İşle ile taşı ekleyeceğin peri seç. 13'ten sonra 1 gelmez.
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

Sunucu süre dolduğunda hamleyi tamamlar. Dört tur üst üste süre aşımında maç iptal edilir. WebSocket bildirimi kesilirse uygulama sunucudan güncel durumu sorgular. Süre bitince sunucudaki bot oyuncu adına hamle yapar. Oyuncu yeniden geçerli hamle yaptığında kontrol kendisine döner. Çevrimiçi ıstaka dizilimi aynı cihazda masa ve el numarasıyla eşleştirilir.

[Geliştirme kaynakları, beceriler ve doğrulama](docs/arastirma.md)

## 0.15 kayıt ve çip güvenliği

- Kayıt için kullanıcı adı, cep telefonu, e-posta ve 10–128 karakterli şifre gerekir. Yeni cihazda e-posta ve şifreyle giriş yapılır. Telefon numarası giriş bilgisi olarak kullanılmaz ve şifrelenerek saklanır. Profil adı benzersiz değildir. Oyuncu numarası aynı ada sahip kişileri ayırır.
- Önceden açılmış bir oturumla **Hesabıma devam et** seçeneğini kullan. Profilde **E-posta ve şifre** bölümünden hesabına giriş bilgilerini bağla. Eski sürümde sadece telefon kullananlar oturumları kapalıysa eski uygulamada giriş yapıp güncellemelidir. Bir e-posta adresine erişim tek başına hesap sahipliğini kanıtlamaz. Otomatik şifre sıfırlama yoktur.
- Kimlik kaydı için ayrı Durable Object kullanılır. Kaydın adresi normalleştirilmiş giriş adından türetilir. Ham telefon, e-posta ve parola kalıcı kayda yazılmaz. Profil anahtarı rastgele tuz ile PBKDF2 ve AES-GCM kullanılarak saklanır. Altı hatalı denemeden sonra beş dakikalık pencere dolana kadar parola girişi sınırlanır.
- **Çip al** ekranında hazır tutar seç veya elle tam sayı yaz. Yeni taleplerin varsayılan alt sınırı 100 çip, üst sınırı 1.000.000 çiptir. Yönetici panelindeki **Çip yükleme limiti** yeni taleplere uygulanır. Bekleyen tutar değiştirilemez. Tekrarlanan karar bakiyeyi değiştirmez. Hesap engelliyken talep onaylanamaz.
- Aynı dört kişiyle birer saatten kısa aralıklarla art arda dört galibiyet, bir saat içinde aynı rakibe karşı altı galibiyet, bir saatte en fazla iki kazanan gruba sekiz ardışık kayıp veya engelli bir kazanan varsa ödül ve komisyon bekletilir. **İncelemedeki maçlar** bölümünde yönetici ödülü serbest bırakabilir veya tüm oyuncuların girişlerini iade edebilir. Bu sinyaller tek başına hile kanıtı sayılmaz. Moderatör ve oyuncu bu işlemleri yapamaz.
- Yeni çevrimiçi masa açmak ve katılmak için v2 protokolü gerekir. Eski v1 masalarında başlatılmış maçların tamamlanması desteklenir.

## Giriş ve profil

Misafir girişi çevrimdışı çalışır. Çevrimiçi oyun için kayıt gerekir. **Arkadaşlarla → Arkadaş ekle** ekranında ad veya oyuncu numarasıyla ara. İstek onaylandıktan sonra masa sahibi bekleme odasından arkadaşını davet edebilir. Davet alan oyuncu **Arkadaşlarım → İstekler** bölümünden masayı inceleyip katılabilir. Tüm oyuncular yeterli çipe sahip olmalı ve hazır olmalıdır.

Istakada dolu bir konuma bırakılan taş komşuları en yakın boşluğa kaydırır. Dolu sıraya diğer sıradan taş gelirse kenardan taşan taşlar boşalan yere gider. Yan yana dizili seçili per birlikte taşınır.

Profil adı ve avatar, sedir-okey-login Worker üzerinde saklanır. Masa sunucusu bundan bağımsızdır. Bot jetonları ve masa rengi cihazda profil bazında saklanır. Çevrimiçi çipler sunucuda tutulur. Misafir eski cihaz bakiyesini kullanır. Android 6 ve sonrasında oturum anahtarı Android Keystore ile şifrelenir. Çıkış yapmak cihazda kayıtlı anahtarı siler.

Profil hizmetinin testleri için `node server/accounts/test.mjs`, uygulamanın tüm testleri için `bash tool/verify.sh` çalıştır.

## Çok oyunculu ve yönetim

Çok oyunculu ve Arkadaşlarla modlarında oturum gereklidir. Bot jetonları çevrimiçi çip yerine geçmez. Yeni çevrimiçi hesap sıfır çiple başlar. Çip al ekranından tek bir bekleyen talep oluşturulabilir. Yönetim panelinde onaylandığında sunucu bakiyeye bir kere ekler. Çipler oyun içindir. Uygulama ödeme almaz ve nakde çevirme işlemi yapmaz.

[Web yönetim paneli](https://sedir-okey-arena.y7923934.workers.dev/) yönetici e-postası ve şifresiyle açılır. Oyuncu hesabı yönetici yetkisi sağlamaz. Tek aktif oturum 30 dakika geçerlidir. Yeni giriş önceki oturumu iptal eder. Beş hatalı şifre denemesi, ilk denemeden başlayan 15 dakikalık pencerenin sonuna kadar parola girişini durdurur. Önceden etkinleştirilmiş anahtarlar için **Anahtarla giriş** seçeneği korunur.

Cloudflare Worker güncellemelerinde `ADMIN_AUTH` gizli değişkenini koru. E-posta ve şifreyi kaynak koda ekleme. Bu değişken varken ilk kurulum anahtarıyla yeni yönetici oluşturulmaz. Gizli değişkenin biçimi ve geçici verilerle oluşturma örneği `server/arena/admin-test.mjs` dosyasındadır. Parola değişikliğinde yeni rastgele tuz kullan.

Her dört kişilik çevrimiçi masa için giriş ve kesinti oranları oluşturulma anında sabitlenir. Varsayılan 100 çip girişte 400 çipten önce %5 masa, kalan 380 çipten %5 kazanan kesintisi düşer. Kazanana 361 çip aktarılır. Beklerken kesinti yapılmaz. 35 saniye bağlantısı kesilen oyuncu bekleme listesinden çıkar. Başlamış elde lobiye dönülüp Masaya dön seçilebilir. Beraberlikte, yönetici masayı kapattığında veya art arda dört süre aşımında girişler iade edilir. Yönetim panelindeki oranlar tam sayıdır. Sıfır oran kesintiyi kapatır.

Hizmet server/arena/wrangler.jsonc ile tanımlıdır. Kimlik doğrulama mevcut Profile nesnesiyle, bakiye ve masa değişiklikleri tek Arena nesnesinde atomik işlemlerle yürütülür. Güncel oyun motoru için önce dart compile js -O2 server/bridge.dart -o server/engine.js çalıştır. Maç durumu masa başına ayrı bir Match nesnesinde saklanır. Panelde salon girişini ve iki kesintiyi ayarlayabilir, çip hareketlerini ve şikâyetleri inceleyebilirsin. Gelir dönemleri UTC esaslıdır. Kullanıcı dizini ve sıralama kayıtları 256 kişilik sayfalarla okunur. Çevrimiçi oyuncu sayısı son 45 saniyedeki etkinlikten hesaplanır.

Tüm testler için `bash tool/verify.sh`, Linux yazılım çizimiyle sürükleme ölçümü için ardından `bash tool/fps.sh` çalıştır. Android yayın derlemesi için `flutter build apk --release` kullan. Mevcut APK ile güncelleme uyumu için varsayılan derleme test imzalıdır. Mağaza derlemesinde sahibinin anahtar deposuyla EFSANA_UPLOAD_STORE, EFSANA_STORE_PASSWORD, EFSANA_KEY_ALIAS ve EFSANA_KEY_PASSWORD ortam değişkenlerini güvenli biçimde tanımlayıp `flutter build appbundle --release` kullan. Anahtarları depoya koyma. Farklı sertifikalarla imzalanmış APK'lar birbirinin üzerine yüklenemez.

## 0.14 çok oyunculu özellikleri

- Lobideki madalyaya dokunarak son 30 sonuç, net çip farkı ve kazanma oranını gör. Günlük giriş ödülü 10 XP verir. Günün üçüncü tamamlanmış maçı otomatik 30 XP kazandırır. İadeler bu sayılara dahil edilmez. Bronz, Gümüş, Altın ve Elmas eşikleri sırasıyla 0, 250, 800 ve 2000 XP olarak belirlenmiştir.
- Haftalık kupa pazartesi 00.00 UTC itibarıyla başlar. İlk beş tamamlanan maçtan sonra galibiyet sayısıyla sıralamaya girersin. Bu format eleme turnuvası değildir.
- Yönetici tek bir sınırlı moderatör anahtarı oluşturabilir veya iptal edebilir. Moderatör canlı masadaki sırayı, taş sayılarını ve puanları görür ve şikâyetleri inceleyebilir. Bakiye görüntüleme, çip onaylama, salon düzenleme ve masa kapatma yetkisi yoktur.
- Aynı dört kişi arka arkaya birer saatten kısa aralıklarla oynar ve aynı oyuncu veya ekip dört kez kazanırsa panelde inceleme kaydı açılır. Otomatik ceza verilmez.
- Cüzdan değişiklikleri için aynı veri deposunda UTC gününe göre dönüşümlü yedi bakiye kaydı ve ayrıca hareket geçmişi tutulur. Bu özellik harici sunucu yedeği sağlamaz.
- `node tool/load.mjs` derlenmiş motor ve bellek içi depoyla 400 sentetik oyuncuyu 100 masada çalıştırır. Ağ ve canlı Cloudflare kapasitesini ölçmez.

### İsteğe bağlı iletişim doğrulaması

Arena Worker üzerinde VERIFY_URL ve VERIFY_TOKEN birlikte ayarlanırsa yeni kayıt ve hesap bağlama sırasında altı haneli kod gerekir. Yalnızca bir değer ayarlanırsa bu işlemler durur. HTTPS gönderim hizmeti Bearer yetkisiyle JSON POST alır, contact alanında normalleştirilmiş adres veya numara, code alanında kod bulunur. Başarı yanıtı 2xx olmalıdır. Kod beş dakika ve beş deneme için geçerlidir. Aynı adrese dakikada bir, 24 saatte sekiz gönderim sınırı vardır. Eski hesaplar geriye dönük doğrulanmaz.
