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
│   ├── content/         #   Günün Ayeti veri seti üreticisi (Tanzil)
│   └── site/            #   gizlilik politikası (yayına kopyalanır)
└── docs/app-store/      # App Store metinleri ve inceleme notları
```

Kural: App ve Widget target'ları iş mantığı içermez; mantık `Packages/` içindedir. Yeni ekran/dosya
çoğunlukla bir pakete eklenir, böylece `.pbxproj` nadiren değişir.

## Veri akışı

```
mtopal (~86 gün) ─┐                ┌─ manifest.json   (killSwitch, dataVersion, katalog SHA-256)
                  ├─ 0 dk karşılaştır ─ yayın kapıları ─┼─ districts.json  (ülke/şehir/ilçe kataloğu)
emushaf (~32 gün) ┘                └─ times/<id>.json (gün bazında utcOffsetMinutes ile vakitler)
```

- Workflow (`.github/workflows/data-sync.yml`): haftalık tam derleme; `config.json` değişince yalnızca manifest.
- Kaynaklar uyuşmazsa ilçe yayınlanmaz, son doğrulanmış veri korunur. Taze olmayan ilçe oranı %2'yi veya
  geçmişi değişen ilçe oranı %5'i aşarsa yayın tamamen durur.
- **Kill-switch:** `data-pipeline/config.json` → `"killSwitch": {"enabled": true, "message": "..."}` ve main'e push.
  Uygulama ve widget'lar vakit göstermeyi bırakıp mesajı gösterir; `false` yapınca geri döner.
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

Pipeline'ı yerelde denemek (kaynaklar hız sınırlı; tam derleme ~1,5 saat):

```sh
python3 data-pipeline/builder_all.py --out out --limit-cities 1 --report report.md
```

## Çalışma kuralları

- `main`'e doğrudan commit yok; `feature/…`, `fix/…`, `chore/…` dalları.
- Her PR diğer ekip üyesinin onayıyla, **squash merge** ile birleşir.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.
- Xcode'a yeni dosya eklendiyse ekip arkadaşına haber ver, PR'ı bekletme (`.pbxproj`).

## Veri ve içerik

- Vakitler: Diyanet İşleri Başkanlığı takvimi referans alınır; resmi kurum bağlantısı yoktur.
- Kur'an Arapça metni: [Tanzil Project](https://tanzil.net) (değiştirilmeden, atıf ile).
- Günün Ayeti: `python3 data-pipeline/content/build_verses.py` → `Packages/ContentKit/Sources/ContentKit/Resources/verses.json`
  (referanslar `data-pipeline/content/verse_refs.txt`; lisanslar `Resources/CONTENT_LICENSES.md`, meal için hukuki teyit bekleniyor).
