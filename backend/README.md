# İlham arka ucu (Supabase)

Yönetici panelinden yayınlanan sabitlenmiş mesajlar (ayet, hadis, serbest mesaj) ve duyuru push'ları.
Vakit verisi burada değil; o, `data-pipeline/` ile GitHub Pages'ten yayınlanır.

```
panel (Supabase Auth + TOTP) ──► public.messages ──(onay: dört göz)──► private.feed_items
                                        │                                   │
                                        └─► push_jobs ──► send-push ──► APNs │
                                                                            ▼
                                               publish-feed ──► Storage feed/v1/pinned.json ──► uygulama/widget/saat
```

- **Uygulama tablolara erişmez.** Yalnızca herkese açık statik `feed/v1/pinned.json` okunur (sözleşme:
  `docs/pinned-feed.md`). Ölçek ve ücretsiz katman için tek küçük, önbelleklenebilir dosya.
- **Dört göz** (SQL tetikleyicisi, panel atlatılsa da geçerli): serbest mesaj, push ve kütüphane dışı metin, onu
  yazmayan ikinci yönetici onaylamadan yayınlanmaz. Yayındaki metin düzenlenemez (önce taslağa alınır).
- **Push sınırları:** 23:00–07:00 arası yok, günde en fazla bir; ikisi de yalnızca "acil" işaretiyle aşılır.
- **Gizlilik:** `push_devices` yalnızca APNs jetonu, ortam ve sürüm tutar; kullanıcı kimliği ve konum yok.
  Kullanıcı duyuruları kapatınca jeton silinir.

## Yerel geliştirme

```bash
cd backend
supabase start                     # şema: supabase/migrations
supabase test db                   # pgTAP: erişim, dört göz, push kuralları, denetim kaydı, feed
cd supabase/functions && deno test --allow-env _shared/
supabase functions serve --env-file <dosya>   # CRON_SECRET=… (48+ karakter)
```

## Canlıya alma (bir kez)

1. Supabase'de `ilham` projesi (AB bölgesi). `supabase link --project-ref <ref>` → `supabase db push`.
2. Auth: e-posta kaydı kapalı (`enable_signup = false`), TOTP açık. Yöneticiler davetle eklenir; sonra SQL ile:
   `insert into public.admins (user_id, display_name) values ('<auth.users id>', 'Uğur');`
3. Gizli anahtarlar: `supabase secrets set CRON_SECRET=… APNS_KEY_P8="$(cat AuthKey_XXXX.p8)" APNS_KEY_ID=… APNS_TEAM_ID=JZDSNA36C9`
4. `supabase functions deploy publish-feed register-device send-push`
5. Vault'a `project_url` ve `cron_secret`, sonra `supabase/deploy/schedule.sql` (pg_cron: feed 5 dk, push 1 dk).
6. Uygulama `Info.plist`: `IlhamPinnedFeedURL = https://<ref>.supabase.co/storage/v1/object/public/feed/v1/pinned.json`.
   Bu anahtar eklenene kadar uygulama hiç istek atmaz.

APNs anahtarı (`.p8`) Ufuk'un geliştirici hesabından (takım JZDSNA36C9) oluşturulur; repoya konmaz.
