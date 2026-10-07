# İlham

Ezan vakitleri (Diyanet referanslı), günün ayeti/hadisi, widget/kilit ekranı ve zikirmatik içeren iOS uygulaması.

## Yapı

```
Ilham/
├── App/                 # Xcode app target (composition root)
├── Features/            # SwiftUI ekranları (app target)
├── Widgets/             # Widget extension target
├── Packages/            # Yerel Swift Package'lar (iş mantığı, test edilebilir)
│   ├── CoreKit/         #   App Group atomik JSON deposu (app + widget ortak)
│   ├── PrayerTimesKit/  #   vakit modelleri, sonraki vakit/geri sayım, bildirim motoru
│   └── ContentKit/      #   ayet/hadis modeli, günün içeriği
└── data-pipeline/       # Python: vakit verisini çeker, doğrular, GitHub Pages'e yayınlar
```

Kural: App ve Widget target'ları iş mantığı içermez; mantık `Packages/` içindedir.

## Gereksinimler

- Xcode (iOS 17+ SDK), Swift 6
- `brew install swiftlint`

## Paket testleri

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
for p in CoreKit PrayerTimesKit ContentKit; do (cd Packages/$p && swift test); done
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
