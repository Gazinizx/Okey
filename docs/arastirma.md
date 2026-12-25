# Efsane101 geliştirme kaynakları

## Sonuç

Klasik Okey ve 101 için tek Dart kural motoru korunuyor. Mobil uygulama aynı kodu doğrudan çalıştırıyor. Worker için bu kod JavaScript'e derleniyor. Eş puanlı perlerde sıralama farklılaşabildiği için iki ortamı aynı hamlelerle sınamak öncelikliydi.

İlk karşılaştırmada 101 oyununda 20 numaralı tohumla 86 ve 87 kimlikli taşlar iki farklı gruba yerleşti. Taşların yüzleri aynıydı. Eş puan durumunda adayların üretilme sırası, eşit bot tercihlerinde taş kimliği kullanılıyor. Sabit örnekler test/rules_test.dart ve server/test.mjs dosyalarında.

## Entegre edilen beceriler

[Codex beceri keşfi](https://developers.openai.com/codex/skills/) ile uyumlu konum .agents/skills dizinidir. Depo içinde açılan oturumlar için AGENTS.md yönlendirme sağlar. Bunlar geliştirme belgeleridir. Android paketine girmezler.

| Kaynak | Kullanım | Lisans |
|---|---|---|
| [Flutter Skills](https://github.com/flutter/skills/tree/4525385100af3536abbe04230bcf2fea265ae56d) | Widget ve entegrasyon testleri, ekran uyumu, yerleşim hataları ve mimari | BSD-3-Clause |
| [Dart Skills](https://github.com/dart-lang/skills/tree/f8b0bb938461e87c0fd0bd440f9777b7febc6c76) | Birim testi ve statik analiz | BSD-3-Clause |
| [Cloudflare Skills](https://github.com/cloudflare/skills/tree/632f781b4a1f889050af7dbf70e83375135ba1ad/skills/durable-objects) | Oda durumu, eşzamanlılık, depolama ve alarm testleri | Apache-2.0 |
| [Efsane101](../.agents/skills/sedir-okey/SKILL.md) | Oyuna özgü kural, dağıtım ve doğrulama adımları | Proje içi rehber |

Kaynak sürümleri ve dosya özetleri [.agents/sources.json](../.agents/sources.json) içinde. Yeni sürüm alırken değişen talimatları, bağlantıları ve lisansları incele. Onaylanan sürümün dosyalarını ve kayıtlarını birlikte güncelle. Kaynak bütünlüğü kontrolü yerel kayıtla karşılaştırma yapar. Uzaktan kod indirmez.

## Oyun ve algoritma araştırması

| Kaynak | Efsane101 için karar |
|---|---|
| [Pagat Klasik](https://www.pagat.com/rummy/okey.html) ve [Pagat 101](https://www.pagat.com/rummy/okey101.html) | Sahte okey, yedi çift, açılış, soldan alınan taş ve son taş kontrollerini ayrı ele al. Masa varyantları farklıdır. Örneğin Sedir'de 101 destesi bittiğinde en düşük puanlı tek oyuncu kazanır. |
| [owuzan/okey-game-engine-ts](https://github.com/owuzan/okey-game-engine-ts) | Sabit tohum ve hamle geçmişi yaklaşımı karşılaştırma testine uyarlandı. TypeScript motoruna geçilmedi. Okey değiştirme, katlamalı masa ve takım puanları ayrı kural kararları gerektirir. |
| [enderdincer/okey-game-engine](https://github.com/enderdincer/okey-game-engine) | Kotlin tabanlı alternatifin doğrudan kullanımı Worker ve mobilde ikinci bir kural yolu doğurur. |
| [Rummikub Solver](https://rummikub-solver.readthedocs.io/en/stable/) | Gereksiz joker tüketimini azaltma fikri öneri algoritması için aday. Ortak perleri yeniden düzenleme kuralları 101 ile aynı olmadığından sonuçları doğruluk ölçütü olarak kullanma. |
| [101 sıralama](https://github.com/cemhafiz/101-Okey-Serial-Placing-Algorithm) ve [101calculator](https://github.com/f/101calculator) | Depo metaverisinde lisans saptanmadı. Kod veya varlık alınmadı. |
| [makalin/Okey101](https://github.com/makalin/Okey101) | Tarayıcı tabanlı arayüz örneği. Mevcut Flutter çizimleri korundu. |

## Öncelikli iyileştirmeler

1. **Gerçek oda kesintisi.** [Durable Objects](https://developers.cloudflare.com/durable-objects/best-practices/rules-of-durable-objects/) ve [Workers Vitest](https://developers.cloudflare.com/workers/testing/vitest-integration/) ile gerçek çalışma zamanında iki eşzamanlı hamle, yeniden bağlanma ve alarm sonrası oda silme test edilmeli. Mevcut Node testinde depolama taklidi var. Aynı revizyonun iki kez işlenmediğini doğrulamak ilk hedef.
2. **Telefon performansı.** [Flutter performans kılavuzu](https://docs.flutter.dev/perf/best-practices), [profil testi](https://docs.flutter.dev/cookbook/testing/integration/profiling) ve [Android kare süreleri](https://developer.android.com/topic/performance/vitals/render) uyarınca gerçek cihazda profil modunda taş sürükleme, dolu masa ve iki jokerli per araması ölçülmeli. Özellikle centre ve rack içindeki tekrarlı hesaplar ölçüm adayı. 60 Hz için kare başına yaklaşık 16,7 ms var. Yerel bot koşusu telefon ölçümü değildir.
3. **Görsel gerileme.** [Flutter oyun şablonları](https://github.com/flutter/games/tree/e3ba3c566e332c6f6c0dd54ce2a6306b7abf114b/templates/card) ve [test katmanları](https://docs.flutter.dev/testing/overview) doğrultusunda aynı dağıtım ve yazı tipleriyle ekran görüntüsü karşılaştırmaları eklenebilir. [Patrol](https://github.com/leancodepl/patrol) sistem izinleri ve uygulama yaşam döngüsü için değerlendirilebilir. [Flame](https://github.com/flame-engine/flame) sürekli çalışan bir oyun döngüsü gerektiren sahnelerde faydalı olabilir. Sıra tabanlı ıstaka için ölçülmüş bir ihtiyaç bulunmadığından yeni motor eklenmedi.

## Tekrarlama

Flutter 3.29.3, JDK 17 ve Node 24 ile depo kökünde çalıştır.

```sh
flutter pub get
bash tool/verify.sh
```

Her iki modda 0–99 tohumları çalışır. Dart botları hamleleri üretir. Node, aynı başlangıç durumunu ve hamleleri derlenmiş motorla yeniden oynatır. Her adımda hata sonucu, tüm oyun durumu, kapalı deste sayısı ve diğer oyuncuların ellerinin gizliliği kontrol edilir. Bot kararları ikinci kez hesaplanmaz. Bu kontrol iki motorun tutarlılığını ölçer. Kural doğruluğu ayrıca örnek testlere dayanır.

Kapsam raporu coverage/lcov.info içine yazılır. Bu rapor Flutter testlerinin çalıştırdığı satırları içerir. JavaScript ve canlı ağ kapsamını göstermez.

## 101 yardımsız masa

[101 Okey Plus destek merkezi](https://zyngasupport.zendesk.com/hc/tr/categories/115000413172-101-Okey-Plus) üzerinden karşılaştırılan kurallar arasında [yardım sayacı](https://zyngasupport.zendesk.com/hc/tr/articles/115003537992), [perler arasında boşluk ve katlama](https://zyngasupport.zendesk.com/hc/tr/articles/115003539492), [soldan alınan taşı kullanma](https://zyngasupport.zendesk.com/hc/tr/articles/115003520231), [çiften seriye işleme](https://zyngasupport.zendesk.com/hc/tr/articles/115003521391), [okeyle bitiş](https://zyngasupport.zendesk.com/hc/tr/articles/115003539052) ve [eşli puanlama](https://zyngasupport.zendesk.com/hc/tr/articles/115003521511) yer alır. Efsane101'de elle seçilen gruplar ayrı kaydedilebilir. Boşlukla ayrılan gruplar ıstakada anında işaretlenir. Yalnızca oyuncu onayladığında masaya açılır.
