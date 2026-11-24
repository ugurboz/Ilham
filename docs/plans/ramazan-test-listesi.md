# Ramazan 2027 Sürümü — Cihaz Üzerinde Kontrol Listesi

Bu liste, Ramazan sürümü (~20 Ocak 2027 inceleme hedefi) öncesinde gerçek iPhone üzerinde yapılacak son doğrulamaları içerir.

## 1. Ramazan Live Activity (Kilit Ekranı + Dynamic Island)
- [ ] Uygulamayı Xcode üzerinden `-IlhamDemoRamadanActivity 1` başlatma argümanıyla (DEBUG derlemesi) açın.
- [ ] Kilit ekranında sahur / iftar geri sayım kartının doğru göründüğünü ve metinlerin taşmadığını kontrol edin.
- [ ] Dynamic Island (kompakt, minimal ve genişletilmiş görünüm) üzerinde geri sayım ve ilçe bilgisinin okunabilir olduğunu doğrulayın.
- [ ] Kilit ekranı veya Dynamic Island görünümüne dokunulduğunda uygulamanın **Bugün** sekmesine açıldığını doğrulayın.

## 2. Bildirim Sesi ve Sessiz Mod Davranışı
- [ ] Ayarlar → Bildirimler üzerinden seçili bir vakit için ezan sesi seçin ve yakın tarihli bir test/vakit bildiriminin sesli çaldığını doğrulayın.
- [ ] iPhone yan anahtarı / Sessiz Mod açıkken (veya yalnızca titreşim seçeneği etkinken) bildirimin ses çıkarmadan titreşimle ulaştığını kontrol edin.
- [ ] Bildirim üzerindeki **Kıldım** ve (kaza takibi açıksa) **Bir kaza kıldım** eylemlerinin uygulamayı açmadan doğru işlendiğini kontrol edin.

## 3. Cuma Kartı, 11:5x Hatırlatması (#67) ve Hicri Takvim (#69)
- [ ] Cuma gününde Bugün ekranında **Hayırlı Cumalar** kartının göründüğünü kontrol edin (öğleden önce öğle vakti saati, hadis, **Paylaş** görseli ve **Hutbeyi oku** bağlantısı).
- [ ] Ayarlar → Bildirimler altında **Cuma hatırlatması** seçeneğinin açık olduğunu ve Cuma öğlesinden 60 dakika önce (11:5x) hatırlatma bildiriminin planlandığını/geldiğini doğrulayın.
- [ ] Bugün ekranındaki hicri tarihe dokunarak **Hicri Takvim** sayfasını açın; Şubat 2027 ayına geçip **8 Şubat 2027 (Ramazan başlangıcı)** gününün vurgulandığını ve ayın özel günleri listesinde göründüğünü doğrulayın.

## 4. Widget'tan Doğrudan Sekme Açılışı (#70)
- [ ] Uygulama açıkken **Kur'an** (veya **Ayarlar**) sekmesinde bırakıp ana ekrana dönün.
- [ ] Ana ekran veya kilit ekranındaki vakit/iftar widget'ına dokunun → uygulamanın **Bugün** sekmesinde açıldığını doğrulayın.
- [ ] Günün Ayeti ve Hadisi widget'ına dokunun → uygulamanın **İçerik** sekmesinde açıldığını doğrulayın (sabitlenmiş mesaj gösteriliyorsa **Bugün** sekmesine açılır).

## 5. İlçe Kapsamı ve İlçe Değişikliği (Yurt Dışı Yok)
- [ ] İlçe seçicinin yalnızca Türkiye ilçelerini listelediğini (yurt dışı ilçelerin henüz açık olmadığını) doğrulayın.
- [ ] Başka bir Türkiye ilçesi (ör. Ankara / Çankaya veya İzmir / Konak) seçin.
- [ ] Bugün ekranındaki vakitlerin, sıradaki vakit geri sayımının ve widget'ların seçilen yeni ilçeye güncellendiğini doğrulayın.
- [ ] Bildirim kuyruğunun yeni ilçenin vakit saatlerine göre güncellendiğini (eski ilçenin saatlerinden bildirim gelmediğini) kontrol edin.
