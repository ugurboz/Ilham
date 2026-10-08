# İlham - iOS App Icon Design Notes

## 🎨 Konsept: "Huzura Açılan Kapı ve İlham Işığı"
Tasarımın temelini, ruhani bir sükuneti temsil eden **Mihrap** kemeri oluşturmaktadır. Mihrap, içsel yönelişi ve huzuru simgelerken; içerisine yerleştirilen zarif **Hilal** ve dikey bir ışık huzmesi formundaki **4 Köşeli Yıldız**, uygulamanın adı olan "İlham"ı doğrudan görselleştirmektedir. 

Tasarımda tamamen vektörel ve geometrik şekiller kullanılmış, dışarıdan hiçbir font veya raster görsel (PNG/JPG vb.) eklenmemiştir. Kompozisyon, tek odaklı ve sade tutularak 29pt (Ayarlar, Bildirimler vb. ufak alanlar) gibi çok küçük boyutlarda bile net okunabilmesi hedeflenmiştir.

## 📐 Apple HIG (Human Interface Guidelines) Uyumu
* **Tam Kare (1024x1024):** Dosyalar kenarları kesilmemiş (clip edilmemiş) tam bir kare olarak teslim edilmiştir. iOS, squircle (yuvarlatılmış köşeler) maskesini sistemsel olarak otomatik uygular.
* **Güvenli Alan (Safe Margin):** Mihrabın tepe noktası ve alt kaidesi, iOS'in otomatik keseceği 230px'lik köşe radyanlarından (squircle radius) güvenli bir mesafede tutulmuştur. İkon maskelendiğinde hiçbir ana detay kesilmeyecektir.
* **Metinsizlik:** HIG ikon kurallarına sadık kalınarak logoya tipografi/metin eklenmemiştir.

## 🎨 Renk Paleti ve Kodları

### Ana Tema (Light Mode - `icon.svg`)
* **Arka Plan:** Sıcak Krem (`#F4F1EA`) – Göze yumuşak gelen, premium ve organik bir hissiyat sunar. İnce bir radial gradient ile ortadan dışa hafifçe koyulaşarak derinlik katar.
* **Ana Gövde:** Derin Yeşil-Turkuaz (`#1F7A6D` ortalamasında `#228A7C` -> `#186156` gradient) – Modern, sakinleştirici ve güven veren bir İslami yeşil/turkuaz tonu.
* **Hilal:** Sıcak Beyaz / İnci (`#FFFFFF` -> `#E8E2D2`).
* **İlham Yıldızı & Vurgular:** Açık Turkuaz (`#5CC8B4`).

### Koyu Mod Varyantı (Dark Mode - `dark.svg`)
* **Arka Plan:** Çok Koyu Gece Yeşili (`#0A1C19` -> `#050E0C`) – Siyahın kasvetinden kaçınarak markanın turkuaz karakterini koruyan derin bir gece tonu.
* **Ana Gövde:** Koyu Zümrüt (`#12352F`).
* **Vurgu & Neon Etkisi:** `icon.svg`'de sade bir çizgi olan mihrap çerçevesi, koyu modda `#5CC8B4` renginde parlayan bir neon stroke efekti alır. Yıldız ve hilal de koyu modda "karanlıkta parlayan ilham" temasına uygun şekilde daha güçlü bir aydınlatmaya (glow) sahiptir.

## 💡 Tasarım Kararları ve Nedenleri
1. **Neden 4 Köşeli Yıldız?** 
   Geleneksel 8 köşeli yıldızlar küçük boyutlarda karmaşık görünebilir ve pikselleşebilir. 4 köşeli zarif yıldız (sparkle); hem ilhamı/aydınlanmayı hem de günümüz modern arayüzlerinde (örn: Apple Intelligence) "akıllılık ve ilham" metaforunu temsil eden son derece temiz, premium bir semboldür. Yıldızın alt ucu, hilalin kolları arasına hafifçe girerek mükemmel bir "iç içe geçmişlik" (interlocking) yaratır.
2. **Kademeli Mimari Kaide:**
   Mihrabın arka plan üzerinde havada asılı kalıp bir "sticker" gibi durmasını engellemek için ikonun alt kısmına 2 kademeli, gölgeli bir kaide (base tier) eklenmiştir. Bu, Apple'ın sevdiği "fiziksel bir obje" hissiyatını (3D depth / Material design) çok zarif bir şekilde sağlar.
3. **Mihrap İçindeki Minimal Noktalar (Yıldızlar):**
   Mihrabın arka planına serpiştirilen opasitesi düşürülmüş minik noktalar, kubbe veya gökyüzü altındaki spiritüel derinliği simgeler. Ana kompozisyonu bozmadan ikona zenginlik (texture) katar.


## 🔄 Revizyon 2 (iOS 18 Güncellemesi)
- **Kompozisyon Büyütmesi:** Kemer yüksekliği tuvalin ~%72'sine (736px) çıkarıldı, tasarım dikeyde optik merkeze (hafifçe yukarıya) sabitlendi. Yıldız ve hilal arasındaki boşluk altın orana yakın, dengeli bir mesafeye oturtuldu.
- **Sadeleşme:** Alt kademeli mimari kaideler ve kemer içindeki nokta (yıldız) serpintileri tamamen kaldırılarak daha ikonik, zemine "düz ve temiz" oturan bir bitiş sağlandı.
- **Dark Mode (iOS 18 Uyumlu):** Koyu mod ikonunda (`dark.svg`) arka plan katmanı tamamen kaldırılarak **şeffaf (transparent)** hale getirildi. Artık iOS 18'in işletim sistemi seviyesindeki kendi koyu arka planına kusursuz entegre olacaktır.
- **Tinted Mode (Renklendirilmiş Varyant):** Yeni iOS 18 özelliklerinden biri olan "Tinted App Icons" uyumluluğu için `tinted.svg` dosyası oluşturuldu. Bu dosya sadece siyah, gri ve beyaz vektörlerden ve alfa şeffaflıklarından oluşur. Apple'ın renk matrisiyle, kullanıcının belirlediği herhangi bir renk teması (örn. Kırmızı, Sarı, Mavi) üzerine dinamik olarak hacimli bir 3D hissiyle renklenecektir.
