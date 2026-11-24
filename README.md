# İlham

Ezan vakitleri (Diyanet referanslı), günün ayeti/hadisi, widget/kilit ekranı ve zikirmatik içeren iOS uygulaması.

## Yapı

```
Ilham/
├── App/                 # Xcode app target: yalnızca bağlama (IlhamApp, BGAppRefresh)
├── Widgets/             # Widget extension: Sonraki Vakit, Günün Ayeti
├── Config/              # Info.plist ekleri ve entitlements
├── Packages/            # Yerel Swift Package'lar (tüm mantık ve ekranlar, test edilebilir)
│   ├── CoreKit/         #   App Group atomik JSON deposu (app + widget ortak)
│   ├── PrayerTimesKit/  #   modeller, vakit hesabı, veri deposu (manifest/kill-switch),
│   │                    #   bildirim planlayıcı, konumdan ilçe, widget timeline
│   ├── ContentKit/      #   ayet modeli, paketli Günün Ayeti veri seti
│   └── IlhamUI/         #   SwiftUI ekranları, AppModel, tasarım sistemi
├── data-pipeline/       # Python: vakitleri çeker, 0 dk çapraz doğrular, yayınlar
│   ├── content/         #   Günün ayeti, dualar, hadisler ve Kur'an veri seti üreticileri (Diyanet)
│   └── site/            #   gizlilik politikası (yayına kopyalanır)
└── docs/app-store/      # App Store metinleri ve inceleme notları
```

Kural: App ve Widget target'ları iş mantığı içermez; mantık `Packages/` içindedir. Yeni ekran/dosya
çoğunlukla bir pakete eklenir, böylece `.pbxproj` nadiren değişir.

## Veri akışı

```
Diyanet resmi sayfa ─┐                  ┌─ manifest.json   (killSwitch, dataVersion, katalog SHA-256)
 (31 gün + yıllık)   ├─ 0 dk karşılaştır ─ kapılar ─┼─ districts.json  (ülke/şehir/ilçe kataloğu)
emushaf (~32 gün) ───┘                  └─ times/<id>.json (gün bazında utcOffsetMinutes ile vakitler)
```

- Kaynaklar `data-pipeline/config.json` → `sources` ile seçilir: `primary` (resmi Diyanet sayfası), `fallbacks`
  (birincil bir ilçede başarısız olursa sırayla denenen API'ler), `check` (her hafta değişen örnek ilçelerde 0 dk
  karşılaştırma). Yeni API eklemek: `fetcher.py` sonundaki "kaynak kaydı" açıklaması. Derleme durursa veya
  uyarı çıkarsa (kapsam < `minCoverageDaysAlert` gün, yedek kullanıldı) workflow `veri-uyarisi` etiketli issue açar.
- Birincil kaynak namazvakitleri.diyanet.gov.tr (resmi sayfa, ilçe başına tek istek); emushaf yansısı ile ortak
  günlerde dakikası dakikasına karşılaştırılır. Yayınlanan tablo bugünden başlayan kesintisiz kısımdır
  (aralık ayında aylık tablo yıllık tabloya bağlanınca ufuk ~1 yıla çıkar).
- Workflow (`.github/workflows/data-sync.yml`): haftada iki tam derleme (~40–60 dk); `config.json` değişince
  yalnızca manifest (hızlı acil durum yolu). Diyanet resmi düzeltme yaparsa elle `accept_rewrites` ile çalıştırın.
- Kaynaklar uyuşmazsa ilçe yayınlanmaz, son doğrulanmış veri korunur. Taze olmayan ilçe oranı %2'yi veya
  geçmişi değişen ilçe oranı %5'i aşarsa yayın tamamen durur.
- **Dini günler:** `/v1/religious-days.json` (tüm Türkiye için tek dosya), her derlemede İstanbul'un tam Diyanet
  tablosundaki hicri tarihten çıkarılır ve 5 ilçeyle karşılaştırılır (tutarsızlık yayını durdurur). Tarih değişirse
  yeni tarih yayınlanır ve issue ile bildirilir. Elle düzeltme: `data-pipeline/religious-days-overrides.json`
  (main'e push → dakikalar içinde yayın).
- **Kill-switch:** `data-pipeline/config.json` → `"killSwitch": {"enabled": true, "message": "..."}` ve main'e push.
  Uygulama ve widget'lar vakit göstermeyi bırakıp mesajı gösterir; `false` yapınca geri döner. İsteğe bağlı:
  `"districtIds": [9541, 9551]` yalnızca bu ilçelerde, `"until": "2027-02-10T00:00:00Z"` bu andan sonra kendiliğinden
  kalkar. 1.0.x gibi eski sürümler bu iki alanı bilmez ve kill-switch'i **her yerde** uygular (güvenli taraf).
  Biçim bozuksa workflow durur ve yayın yapılmaz (`builder_all.kill_switch`); uygulama tarafında bozuk kapsam
  alanları yok sayılıp her yerde uygulanır. Bağlantı geri gelince açık kill-switch hemen yeniden kontrol edilir.
- Uygulama: ilk açılışta İstanbul seed'i (çevrimdışı), konumdan ya da listeden ilçe seçimi; tablo indirilip
  istemcide yeniden doğrulanmadan önbellek değişmez. Yurtdışı için `config.json`'a ülke eklemek yeterli
  (ör. `{"id": 13, "isoCode": "DE"}`); model gün bazında UTC ofseti taşır.

## Gereksinimler

- Xcode (iOS 17+ SDK), Swift 6
- `brew install swiftlint`

## Paket testleri

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
for p in CoreKit PrayerTimesKit ContentKit IlhamUI; do (cd Packages/$p && swift test); done
python3 -m pytest data-pipeline/tests data-pipeline/content/tests   # requirements.txt
```

Pipeline'ı yerelde denemek (kaynaklar hız sınırlı; tam derleme ~40–60 dk):

```sh
python3 data-pipeline/builder_all.py --out out --limit-cities 1 --report report.md
python3 data-pipeline/make_seed.py   # yayından önce: uygulamaya gömülü İstanbul seed'ini yenile
```

## Çalışma kuralları

- `main`'e doğrudan commit yok; `feature/…`, `fix/…`, `chore/…` dalları.
- Her PR diğer ekip üyesinin onayıyla, **squash merge** ile birleşir.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.
- Xcode'a yeni dosya eklendiyse ekip arkadaşına haber ver, PR'ı bekletme (`.pbxproj`).

## Veri ve içerik

- Vakitler: Diyanet İşleri Başkanlığı takvimi referans alınır; resmi kurum bağlantısı yoktur.
- Kur'an Arapça metni: Diyanet İşleri Başkanlığı, Kur'an-ı Kerim (Word) — `python3 data-pipeline/content/build_quran_arabic.py`
  → `data-pipeline/content/quran_diyanet_ar.json`; uygulamada Diyanet'in mushaf yazı tipiyle (Shaikh Hamdullah Mushaf) gösterilir.
- Günün Ayeti: `python3 data-pipeline/content/build_verses.py` → `Packages/ContentKit/Sources/ContentKit/Resources/verses.json`
  (referanslar `data-pipeline/content/verse_refs.txt`; lisanslar `Resources/CONTENT_LICENSES.md`).
- Dualar: `python3 data-pipeline/content/build_duas.py` → `Resources/duas.json` (Kur'an duaları Diyanet metni ve mealinden,
  Peygamber'in duaları hadis veri setinden; liste `data-pipeline/content/dua_refs.txt`).
- Günün Hadisi: `python3 data-pipeline/content/build_hadiths.py` → `Resources/hadiths.json` (Buhârî/Müslim, fawazahmed0/hadith-api; referanslar `data-pipeline/content/hadith_refs.txt`; Türkçe çeviri için hukuki teyit gerekli).
