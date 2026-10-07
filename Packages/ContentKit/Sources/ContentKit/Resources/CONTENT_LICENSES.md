# İçerik Kaynakları ve Lisanslar

Bu klasördeki `verses.json`, `data-pipeline/content/build_verses.py` tarafından aşağıdaki kaynaklardan
otomatik üretilir. Metinler elle yazılmaz veya değiştirilmez; yalnızca baş/son boşluk kırpılır ve bir
aralıktaki ayetler tek boşlukla art arda eklenir. Uygulama içinde "Kaynaklar / Lisanslar" ekranında bu
bilgiler ve tanzil.net bağlantısı gösterilmelidir.

Son kontrol: 2026-10-07.

---

## 1. Arapça Kur'an metni — Tanzil Project

- Kaynak: https://tanzil.net/download/ (Uthmani, Version 1.1, XML; sayfanın varsayılan seçenekleri)
- İndirme adresi: `https://tanzil.net/pub/download/index.php?marks=true&sajdah=true&alef=true&tatweel=true&quranType=uthmani&outType=xml&agree=true`
- Güncellemeler: http://tanzil.net/updates/
- Lisans: Creative Commons Attribution 3.0 + aşağıdaki kullanım şartları (değiştirmek yasak, kaynak
  belirtilmeli, tanzil.net'e bağlantı verilmeli, telif bloğu korunmalı).

İndirme sayfasındaki "Terms of Use" metni (aynen):

> Permission is granted to copy and distribute verbatim copies of the Quran text provided here, but
> changing the text is not allowed. The text can be used in any website or application, provided that its
> source (Tanzil Project) is clearly indicated, and a link is made to tanzil.net to enable users to keep
> track of changes.

Dosyadaki telif bloğu (aynen; şartı gereği burada ve uygulama dağıtımında korunur):

```
# PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK
#====================================================================
#
#  Tanzil Quran Text (Uthmani, Version 1.1)
#  Copyright (C) 2007-2026 Tanzil Project
#  License: Creative Commons Attribution 3.0
#
#  This copy of the Quran text is carefully produced, highly 
#  verified and continuously monitored by a group of specialists 
#  at Tanzil Project.
#
#  TERMS OF USE:
#
#  - Permission is granted to copy and distribute verbatim copies 
#    of this text, but CHANGING IT IS NOT ALLOWED.
#
#  - This Quran text can be used in any website or application, 
#    provided that its source (Tanzil Project) is clearly indicated, 
#    and a link is made to tanzil.net to enable users to keep
#    track of changes.
#
#  - This copyright notice shall be included in all verbatim copies 
#    of the text, and shall be reproduced appropriately in all files 
#    derived from or containing substantial portion of this text.
#
#  Please check updates at: http://tanzil.net/updates/
#
#====================================================================
```

## 2. Türkçe meal — Elmalılı Muhammed Hamdi Yazır (Tanzil `tr.yazir`)

- Kaynak: https://tanzil.net/trans/ → "Turkish — Elmalılı Hamdi Yazır" (`tr.yazir`)
- İndirme adresi: `https://tanzil.net/trans/?transID=tr.yazir&type=txt-2`
- Dosya başlığı: `Name: Elmalılı Hamdi Yazır · Translator: Elmalili Hamdi Yazir · ID: tr.yazir ·
  Last Update: June 4, 2010 · Source: Tanzil.net`
- Mütercim: Elmalılı Muhammed Hamdi Yazır (1878–1942). Meal, Diyanet'in siparişiyle hazırlanan
  *Hak Dini Kur'an Dili* (1935–1938) içindedir. 5846 sayılı FSEK m.27 ve m.30 uyarınca koruma süresi eser sahibinin
  ölümünü izleyen yıldan itibaren 70 yıldır; asıl metin 1 Ocak 2013'ten beri kamu malıdır.

Tanzil çeviri sayfasındaki "Terms of Use" metni (aynen):

> The translations provided at this page are for non-commercial purposes only. If used otherwise, you need
> to obtain necessary permission from the translator or the publisher.
>
> If you are using more than three of the following translations in a website or application, we require
> you to put a link back to this page to make sure that subsequent users have access to the latest updates.
>
> Redistributing the following list in another website is not allowed, unless direct permission is granted
> by the Tanzil Project.

**Hukuki teyit gerekiyor.** Tanzil'deki metin 1930'ların orijinal dilinde değil, günümüz Türkçesine
yaklaştırılmış (sadeleştirilmiş) bir baskıya benziyor; hangi yayınevi/hazırlayıcıya ait olduğu
belirtilmemiş. Sadeleştirme ayrı bir işleme eser (FSEK m.6) sayılırsa hazırlayıcısının hakkı sürüyor
olabilir. Ayrıca Tanzil şartı "yalnızca ticari olmayan kullanım" der; uygulama ücretsiz ve reklamsız
kaldığı sürece bu şarta uyulduğu varsayılmıştır. Ücretli özellik/reklam eklenmeden veya mağazaya
çıkmadan önce bu meal için hukuki görüş alınmalı ya da kaynağı belgelenmiş kamu malı bir metinle
değiştirilmelidir (`build_verses.py` içinde `TRANSLATION_ID`/`TRANSLATION_URL`).

## 3. Sure adları — Türkçe Vikipedi

- Kaynak: "Sureler listesi", sabit revizyon 37447386:
  https://tr.wikipedia.org/w/index.php?title=Sureler_listesi&oldid=37447386
- Lisans: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/). Yalnızca sure adları
  (olgusal veriler) kullanılır; her surenin ayet sayısı Tanzil metaverisiyle karşılaştırılarak doğrulanır.

## 4. Kur'an metaverisi — Tanzil

- Kaynak: https://tanzil.net/res/text/metadata/quran-data.xml (`copyright="(C) 2008-2009 Tanzil.info" license="cc-by"`)
- Kullanım: sure başına ayet sayısı (referans doğrulaması). Uygulamaya gömülmez.
