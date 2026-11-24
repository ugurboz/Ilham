# İlham yönetim paneli

Sabitlenmiş mesaj (ayet, hadis, serbest mesaj) ve duyuru bildirimi yayınlamak için. Telefondan da kullanılır
(ör. bir afetten sonra bilgisayar başında olmadan). Arka uç: `backend/` (Supabase).

- **Giriş:** e-posta + şifre, ardından zorunlu iki adımlı doğrulama (TOTP). Yönetici kuralları veritabanında yalnızca
  MFA ile açılmış oturumda geçerli; panel atlatılsa da değişmez.
- **Dört göz:** serbest mesaj, bildirim ve kütüphane dışı metin, onu yazmayan ikinci yönetici onaylamadan yayınlanmaz.
- **Kütüphane:** uygulamaya gömülü ayet/hadisler (`Packages/ContentKit/…/Resources`) aynı dosyalardan aranır.
- **Yayına çıkış:** onaydan sonra en geç 5 dakikada (`publish-feed` zamanlayıcısı) uygulamaya ve widget'lara ulaşır.

## Geliştirme

```bash
cp .env.example .env.local      # yerel: backend/ içinde `supabase start` çıktısındaki adres ve anon anahtar
npm install
npm run dev                     # http://localhost:5173  ·  ?onizleme → oturumsuz form (yalnızca geliştirmede)
npm test                        # mantık testleri; ILHAM_SUPABASE_* tanımlıysa yerel Supabase'e karşı uçtan uca
npm run build
```

## Yayına alma (Vercel)

Proje kökü `admin/`, derleme `npm run build`, çıktı `dist`. Ortam değişkenleri: `VITE_SUPABASE_URL`,
`VITE_SUPABASE_ANON_KEY` (herkese açık anahtar; yetki RLS + MFA ile). `vercel.json` SPA yönlendirmesi ve güvenlik
başlıklarını (CSP, çerçeveleme yasağı) içerir. Sayfa arama motorlarına kapalıdır (`noindex`).
