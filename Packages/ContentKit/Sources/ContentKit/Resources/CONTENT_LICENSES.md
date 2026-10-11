# İçerik Kaynakları ve Lisanslar

Bu klasördeki `verses.json` ve `duas.json`, `data-pipeline/content/build_verses.py` / `build_duas.py` tarafından
aşağıdaki kaynaklardan otomatik üretilir. Metinler elle yazılmaz veya değiştirilmez; yalnızca baş/son boşluk kırpılır ve
bir aralıktaki ayetler tek boşlukla art arda eklenir. Uygulamada Ayarlar > Kaynaklar ve lisanslar ekranında gösterilir.

**2026-10-11'den beri Kur'an'ın Arapça metni ve meali yalnızca Diyanet İşleri Başkanlığı yayınlarından gelir (bölüm 0 ve
2b); Tanzil'den hiçbir metin uygulamada yoktur.** Bölüm 1, 2 ve 4 tarihî kayıttır.

`hadiths.json` ("Günün Hadisi") ise `data-pipeline/content/build_hadiths.py` tarafından üretilir; kaynak ve
lisans durumu aşağıda 5. bölümdedir (**hukuki teyit gerekli**).

Son kontrol: 2026-10-11 (ayetlerin Arapçası Diyanet'e geçti), 2026-10-08 (hadisler).

---

## 0. Arapça Kur'an metni — Diyanet İşleri Başkanlığı

- Kaynak: Diyanet İşleri Başkanlığı, Kur'an Yolu > Yayınlar > "Kur'an-ı Kerim (Word)"
  (https://kuran.diyanet.gov.tr/Yayinlar, dosya: https://kuran.diyanet.gov.tr/Content/dosyalar/kuran.docx).
  © T.C. Diyanet İşleri Başkanlığı.
- Üretici: `data-pipeline/content/build_quran_arabic.py` → `data-pipeline/content/quran_diyanet_ar.json` (114 sure, 6236 ayet;
  kaynak dosyanın SHA-256'sı JSON'da). Metin kelimesi kelimesine alınır; yalnızca ayet sonu numaraları (﴿n﴾) ayırıcı olarak
  çıkarılır, satır sonları tek boşluğa indirilir. Fatiha dışındaki surelerin numarasız besmelesi ayet sayılmaz.
- Doğrulama (2026-10-11): sure başlıkları ve ayet numaraları 1..n kesintisiz; 6236 ayetin tamamı önceki Tanzil metniyle
  kelime sayısı bakımından aynı ayete denk gelir (tek fark Fatiha 1: Diyanet besmeleyi ﷽ tek karakteriyle yazar).
- Kullanıldığı yerler: günün ayeti (`verses.json`), dualar (`duas.json`) ve Kur'an okuma ekranı (`quran.json`, her meal
  bloğunun `arabic` alanı; `build_quran_bundle.py`). Okuma ekranında Türkçe / Arapça / İkisi seçilebilir.
- Sayfada kullanım şartı yazmamaktadır; proje sahibinin kararıyla (2026-10-11) kullanılır.

### Mushaf yazı tipi — Shaikh Hamdullah Mushaf

- Dosya: `ContentKit/Resources/Fonts/KuranKerimFontHamdullah.ttf`, aynı sayfadaki "Kur'an-ı Kerim Hamdullah" yazı tipi
  (https://webdosya.diyanet.gov.tr/kuran/kuranikerim/dosyalar/font/KuranKerimFontHamdullah.ttf).
- Yazı tipi dosyasındaki telif: "Copyright (c) 2011 by Muhammet Abay. All rights reserved." Diyanet, Word dosyasıyla
  kullanılmak üzere herkese dağıtır; uygulamaya gömme için yazılı izin yoktur, proje sahibinin kararıyla (2026-10-11)
  kullanılır. Diyanet metnindeki Türk mushafı işaretleri (ör. yatık kesre, U+06EA) Amiri gibi genel yazı tiplerinde yanlış
  görünür; bu yüzden gereklidir. `QuranFontTests` metindeki her karakterin yazı tipinde bulunduğunu doğrular.

## 1. Arapça Kur'an metni — Tanzil Project

> **2026-10-11'den beri kullanılmıyor** (yerine bölüm 0). Tarihî kayıt.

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

> **2026-10-09'dan beri kullanılmıyor.** Ayetlerin ve dualardaki ayetlerin meali Diyanet mealine geçti (bkz. 2b). Bu
> bölüm tarihî kayıttır.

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

## 2b. Türkçe meal (tam) — Diyanet İşleri Başkanlığı Kur'an-ı Kerim Meâli

**Durum:** Proje sahibinin beyanına göre kullanım izni vardır (2026-10-09). Günün ayeti (`verses.json`) ve dualardaki
ayetler (`duas.json`) bu mealden üretilir (`build_verses.py`, `build_duas.py`); Diyanet'in birlikte çevirdiği ayetler tek
referans olarak gösterilir (ör. Âl-i İmrân 3:16-17).

- Eser: *Kur'an-ı Kerim Meâli*, Diyanet İşleri Başkanlığı Yayınları (Hazırlayanlar: Halil Altuntaş, Muzaffer Şahin),
  12. baskı, 2011. © Diyanet İşleri Başkanlığı.
- Veri: `data-pipeline/content/quran_diyanet_tr.json` (114 sure, 6236 ayet; PDF'te birlikte çevrilmiş ayetler tek kayıt,
  `from`–`to`). Üretici: `build_quran_meal.py`, doğrulama: `check_quran_meal.py`.
- Metin PDF'ten kelimesi kelimesine alınmıştır; yalnızca satır sonu tirelemesi, satır kırılımı, sayfa üst bilgisi ve
  dipnot işaretleri temizlenmiş, dizgide satır ortasına kalmış üç heceleme tiresi (`HYPHENATION_FIXES`) düzeltilmiştir.
  2026-10-09 kontrolü: 5796 kaydın tamamı (boşluk/tire/rakam farkı gözetilmeden) PDF metninde birebir bulunur; 366'sı
  sayfa geçişinde iki parçaya bölünmüştür.
- `footnotes` alanı **doğrulanmamıştır** (sure girişi dipnotları 1. ayete bağlanmış, sayfa geçişinde yarım kalanlar var);
  kullanılmadan önce ayrıca gözden geçirilmelidir.

## 3. Sure adları — Türkçe Vikipedi

- Kaynak: "Sureler listesi", sabit revizyon 37447386:
  https://tr.wikipedia.org/w/index.php?title=Sureler_listesi&oldid=37447386
- Lisans: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/). Yalnızca sure adları
  (olgusal veriler) kullanılır; her surenin ayet sayısı Tanzil metaverisiyle karşılaştırılarak doğrulanır.

## 4. Kur'an metaverisi — Tanzil

> **2026-10-11'den beri kullanılmıyor**: ayet sayıları Diyanet Arapça metninden sayılır.

- Kaynak: https://tanzil.net/res/text/metadata/quran-data.xml (`copyright="(C) 2008-2009 Tanzil.info" license="cc-by"`)
- Kullanım: sure başına ayet sayısı (referans doğrulaması). Uygulamaya gömülmez.

## 4b. Dualar (`duas.json`)

Kur'an duaları ayetlerle aynı kaynaktan (Diyanet Arapça metni ve Diyanet meali, aynı atıf) `build_duas.py` ile alınır; Peygamber'in (S) duaları `hadiths.json`'daki Buhârî kayıtlarıdır (bkz. 5. bölüm). Liste:
`data-pipeline/content/dua_refs.txt`.

## 5. Hadisler (Sahîh-i Buhârî)

> **Güncel durum (2026-10-09):** Türkçe hadis metinleri artık Mehmed Sofuoğlu'nun *Sahîh-i Buhârî ve Tercemesi*
> (Ötüken Neşriyat) eserinden alınmaktadır. Proje sahibinin beyanına göre kullanım için hak sahibinden izin
> alınmıştır; uygulamada mütercim atfı gösterilmez (`attribution`: `Sahîh-i Buhârî`). Metinler
> `data-pipeline/content/bukhari_tr.json` dosyasındadır: tercümeden kelimesi kelimesine alınmış, yalnızca isnad
> çıkarılmış, dipnot işaretleri ve kesin OCR hataları temizlenmiştir; başa yalnızca "<Sahâbî> (R) şöyle demiştir:"
> kalıbı eklenebilir. Kaynakta bulunamayan ya da bozuk olan 16 hadis çıkarıldı (126 hadis); 2026-10-09'da Sofuoğlu metninden 76 hadis daha eklendi (agy ile ayıklandı, kaynağa karşı kelime kelime doğrulandı); veri seti 202 hadistir.
> **2026-10-09 genişletmesi (502 hadis):** Sofuoğlu metninden 78 hadis daha eklendi; numaralar `collect_hadiths.py`
> ile (sıra korumalı hizalama + sahâbî adı kontrolü; numarası bilinen kayıtlarda kabul edilen eşleşmelerin tamamı doğru)
> eşlendi, her biri Claude tarafından okunup seçildi, kesin OCR düzeltmeleri `ocr_fixes_2026-10-09.txt`'de listelendi.
> Ayrıca 222 hadisin Türkçesi aşağıda anlatılan **fawazahmed0/hadith-api `tur-bukhari`** edisyonundan kelimesi kelimesine
> alındı (proje sahibinin 2026-10-09 kararı: "doğrulandığı sürece kaynak fark etmez"). Bu edisyonun mütercimi/hak sahibi
> belirsizdir (aşağıdaki "HUKUKİ TEYİT GEREKLİ" notu bu kayıtlar için geçerlidir). Hangi numaraların hangi kaynaktan geldiği
> `hadith_refs.txt`'deki bölümlerde yazılıdır.
> Arapça metin aşağıdaki fawazahmed0/hadith-api kaynağından gelmeye devam eder. Bu bölümün geri kalanı önceki
> Türkçe kaynağa ait tarihî kayıttır.

### Önceki kaynak: fawazahmed0/hadith-api

**Durum: HUKUKİ TEYİT GEREKLİ.** Depo "Unlicense" ile kamu malına bırakılmıştır, ancak Türkçe çevirilerin
mütercimi/yayıncısı belirtilmemiştir ve çevirilerin kendisi büyük olasılıkla telifli modern Türkçe
tercümelerden derlenmiştir (ayrıntı aşağıda). Depo sahibinin Unlicense beyanı, başkasına ait bir çeviri
üzerinde hak devri sağlamaz. Uygulama mağazaya çıkmadan önce bu metinler için hukuki görüş alınmalı,
yayıncıdan izin istenmeli ya da kaynağı belgelenmiş kamu malı/izinli bir çeviriyle değiştirilmelidir
(`build_hadiths.py` içinde `BOOKS` / `EDITION_SHA256`).

- Kaynak depo: https://github.com/fawazahmed0/hadith-api
- Sabitlenen commit: `df57907be35291c91ad6a6691180e22ca9920784` (2026-06-03)
- İndirilen dosyalar (SHA-256 ile doğrulanır):
  - `https://raw.githubusercontent.com/fawazahmed0/hadith-api/df57907be35291c91ad6a6691180e22ca9920784/editions/ara-bukhari.min.json`
  - `.../editions/tur-bukhari.min.json`, `.../editions/ara-muslim.min.json`, `.../editions/tur-muslim.min.json`
- `editions.json` kaydı (dört edisyon için de): `"author": "Unknown"`, `"source": ""`, `"comments": ""`.
- Metinler kelimesi kelimesine kopyalanır; yalnızca baş/son boşluk kırpılır ve Türkçe metnin sonuna eklenmiş
  editör notları ("Diğer tahric: …", "Tekrar: …", "Fethu'l-Bari Açıklaması: …", "Bu Hadis İleride …",
  "İZAHI İÇİN …") bu işaretten itibaren alınmaz. Hadis metninin kendisinde hiçbir değişiklik yapılmaz.
- Kayıt kimliği `h-<kitap>-<numara>`: numara kaynaktaki `hadithnumber`'dır. Görünen atıf Buhârî'de aynı
  numara ("Buhârî, 13"), Müslim'de kaynaktaki `arabicnumber` alanının tam kısmıdır (Fuâd Abdülbâkî
  numarası; örn. `muslim:6543` → 2564.03 → "Müslim, 2564"). Her kayıt kaynak dosyada bu numarayla bulunabilir.

Depodaki `LICENSE` dosyası (aynen):

```
This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

In jurisdictions that recognize copyright laws, the author or authors
of this software dedicate any and all copyright interest in the
software to the public domain. We make this dedication for the benefit
of the public at large and to the detriment of our heirs and
successors. We intend this dedication to be an overt act of
relinquishment in perpetuity of all present and future rights to this
software under copyright law.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
IN NO EVENT SHALL THE AUTHORS BE LIABLE FOR ANY CLAIM, DAMAGES OR
OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE,
ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
OTHER DEALINGS IN THE SOFTWARE.

For more information, please refer to <https://unlicense.org>
```

Türkçe çevirilerin kaynağı — depo sahibinin 2025-07-30 tarihli yanıtı (aynen,
https://github.com/fawazahmed0/hadith-api/issues/101#issuecomment-3135691030):

> I used [this website](https://web.archive.org/web/20231024232955/http://www.normalift.com/kitap/files/oth/a.say/HAD%C4%B0S-G.htm) for turkish translation. It had many missing hadiths.

Arşivlenen sayfa (normalift.com/kitap) kişisel bir derleme sitesidir; sayfada mütercim, yayınevi, telif ya da
izin bilgisi bulunmamaktadır (2026-10-08 kontrolü). Metinlerin içinden çıkan ipuçları:

- `tur-muslim`: 250'den fazla kayıtta metnin sonunda "A.DAVUDOĞLU" imzası var; isnadlı üslup Ahmed Davudoğlu'nun
  *Sahîh-i Müslim Tercüme ve Şerhi* (Sönmez Neşriyat) tercümesine uyuyor. Ahmed Davudoğlu 1983'te vefat
  etmiştir; 5846 sayılı FSEK m.27 uyarınca eser 2053 sonuna kadar korunur. **Telifli olması kuvvetle muhtemel.**
- `tur-bukhari`: mütercim belirtilmemiş; 1.600'den fazla yerde "Fethu'l-Bari Açıklaması" notu, birçok kayıtta
  "Tekrar / Diğer tahric" notları var. Metinler birden fazla modern Türkçe tercümeden (Fethu'l-Bârî Türkçe
  tercümesi dahil) derlenmiş görünüyor; birkaçı *Tecrîd-i Sarîh* üslubunda. **Telifli olması kuvvetle muhtemel.**
- Arapça metinler (`ara-bukhari`, `ara-muslim`): hadislerin Arapça aslı klasik metindir, telif konusu değildir;
  dijital dizgi kaynağı belirtilmemiştir.

Uygulamada gösterilecek atıf (kayıtlardaki `attribution` alanı):

- Buhârî: `Sahîh-i Buhârî · Arapça ve Türkçe metin: fawazahmed0/hadith-api (ara-bukhari, tur-bukhari); Türkçe mütercim kaynakta belirtilmemiş`
- Müslim: `Sahîh-i Müslim · Arapça ve Türkçe metin: fawazahmed0/hadith-api (ara-muslim, tur-muslim); Türkçe tercüme Ahmed Davudoğlu'na ait görünmektedir`

Alternatif araştırması (2026-10-08): Buhârî/Müslim'in Türkçe çevirisini toplu indirilebilir ve açık lisanslı
sunan başka bir kaynak bulunamadı (sunnah.com ve türevleri yalnızca Arapça/İngilizce). Kamu malı aday:
Ahmed Naim'in *Tecrîd-i Sarîh Tercemesi* (Ahmed Naim 1934'te vefat etti; ancak eseri tamamlayan Kâmil Miras
1957'de vefat ettiğinden onun çevirdiği ciltler 31 Aralık 2027'ye kadar korunur); dijital ve yapılandırılmış
bir kopyası tespit edilemedi.

> **Not (2026-10-08):** Sahîh-i Müslim kayıtları veri setinden çıkarıldı (uzun isnad, OCR hataları ve Ahmed Davudoğlu tercümesine bağlı yüksek telif riski). Uygulamada yalnızca Sahîh-i Buhârî (142 hadis) yer alır; Buhârî Türkçesi için de hukuki teyit hâlâ gereklidir.
