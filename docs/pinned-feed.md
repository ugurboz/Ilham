# Sabitlenmiş mesaj feed'i (sözleşme, şema 1)

Yönetici panelinden yayınlanan ayet, hadis ya da serbest mesajların uygulamaya, widget'a ve saate ulaştığı tek yol.
Uygulama veritabanını sorgulamaz; Supabase Storage'daki herkese açık **statik** dosyayı okur:

```
GET https://<proje>.supabase.co/storage/v1/object/public/feed/v1/pinned.json
If-None-Match: "<önceki ETag>"     → 304 ya da 200
```

Adres uygulamaya `Info.plist` → `IlhamPinnedFeedURL` ile verilir. Anahtar yoksa uygulama hiç istek atmaz.

## Belge

```json
{
  "schemaVersion": 1,
  "generatedAt": "2026-12-01T09:00:00Z",
  "items": [
    {
      "id": "6f1c…-uuid",
      "revision": 2,
      "kind": "message",
      "title": "Başımız sağ olsun",
      "body": "…",
      "arabic": null,
      "reference": "Bakara 2:155-156",
      "attribution": "Diyanet İşleri Başkanlığı Kur'an Meali",
      "startsAt": "2026-12-01T09:00:00Z",
      "endsAt": "2026-12-02T21:00:00Z",
      "priority": 0,
      "surfaces": { "app": true, "widget": "until", "widgetUntil": "2026-12-01T21:00:00Z", "watch": true, "push": true }
    }
  ]
}
```

| Alan | Kural |
|---|---|
| `schemaVersion` | `1`. Farklıysa uygulama belgeyi reddeder ve önbellekteki feed'i korur. |
| `items` | En fazla 10 öğe. Yalnızca `endsAt > şimdi` olan öğeler yayınlanır. |
| `id`, `revision` | Aynı `id` birden fazla gelirse en yüksek `revision` kullanılır. |
| `kind` | `verse` \| `hadith` \| `message`. Bilinmeyen tür → o öğe atlanır, diğerleri gösterilir. |
| `title` | ≤ 80 karakter, isteğe bağlı. |
| `body` | 1–600 karakter, boş olamaz. |
| `arabic` | ≤ 1000 karakter, isteğe bağlı (ayetlerde). |
| `reference`, `attribution` | ≤ 120 karakter, isteğe bağlı. |
| `startsAt`, `endsAt` | ISO 8601 UTC. `endsAt > startsAt`. Aralık `[startsAt, endsAt)`. |
| `priority` | Aynı anda birden fazla mesaj varsa büyük olan gösterilir; eşitse en yeni `startsAt`. |
| `surfaces.app`, `surfaces.watch` | Uygulamada / saatte `[startsAt, endsAt)` boyunca. |
| `surfaces.widget` | `none` (widget'ta yok) · `window` (`[startsAt, endsAt)`) · `until` (`[startsAt, min(widgetUntil, endsAt))`; `widgetUntil` zorunlu, `> startsAt`). Panelde "gün boyu" seçeneği, günün başı–sonu aralığıyla `window`'dur. |
| `surfaces.push` | Bilgi amaçlı; push'u sunucu gönderir. |

Kurallara uymayan öğe **sessizce atlanır**: tek bir bozuk öğe feed'in tamamını düşürmez. Uygulama tarafındaki
doğrulama `Packages/ContentKit/Sources/ContentKit/PinnedFeed.swift`, testleri `PinnedFeedTests.swift`.

## Yenileme

- Açılış ve öne gelme: son kontrolden 15 dakika geçtiyse.
- Push alınca ve elle yenilemede: hemen.
- Ağ hatası, 5xx ya da bilinmeyen şema: önbellek olduğu gibi kalır.
- Geri çekilen mesaj bir sonraki başarılı yenilemede kaybolur. Widget'lar `startsAt` / `endsAt` / `widgetUntil`
  anlarında ağa çıkmadan değişir.
