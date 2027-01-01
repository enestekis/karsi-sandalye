# Google Play'in zorunlu şartları

Kaynak: [Geliştirici Programı Politikaları](https://play.google/developer-content-policy/) ve Play Console Yardım. 30 Aralık 2026'da okundu. Göndermeden önce [politika tarihlerine](https://support.google.com/googleplay/android-developer/answer/9934569) yeniden bak.

## Hazır olanlar

| Kural | Ne istiyor | Bizde |
|---|---|---|
| [Hedef sürüm](https://support.google.com/googleplay/android-developer/answer/11926878) | Android 16 (API 36) | API 36 |
| [16 KB bellek sayfası](https://developer.android.com/guide/practices/page-sizes) | 64 bit kütüphaneler uyumlu olmalı | Paketteki arm64 kütüphanelerin hepsi uyumlu |
| [Kullanıcı içeriği](https://support.google.com/googleplay/android-developer/answer/9876937) | Önce kuralları kabul, uygulama içinde şikâyet ve engel, denetim | Kabul ekranı, "Şikâyet et ya da engelle", süzgeç, şikâyet bildirimi |
| [Tam zamanlı alarm](https://support.google.com/googleplay/android-developer/answer/16558241) | `USE_EXACT_ALARM` yalnızca saat ve takvim uygulamalarına | Kullanıcının izin verdiği `SCHEDULE_EXACT_ALARM` kullanılıyor; ayar açılmadan önce nedeni ekranda yazıyor, izin verilmese de uygulama çalışıyor |
| [Kullanıcı verisi](https://support.google.com/googleplay/android-developer/answer/10144311) | Gizlilik sayfası uygulamada ve mağazada, şifreli aktarım | Var, HTTPS |
| [Hesap silme](https://support.google.com/googleplay/android-developer/answer/13327111) | Hesap açılıyorsa silinebilmeli | Hesap yok; telefondaki bilgiler uygulamadan silinebiliyor |

Google ile giriş zorunlu değil.

## Bize özel iki şart

Google, **anonim ya da rastgele sohbet** uygulamalarından Temmuz 2026'dan beri fazladan iki şey istiyor. Asıl işimiz ders sayacı olsa da eşleşme rastgele ve anonim; bu yüzden ikisini de yapıyoruz.

1. **[Reşit olmayanları engelleme](https://support.google.com/googleplay/android-developer/answer/16302250).** Play Console'da hedef yaş olarak **yalnızca 18 ve üzeri** seçilir, aynı ekranda reşit olmayanların erişimini kısıtlayan kutu (Restrict Minor Access) işaretlenir.
2. **[Çocuk güvenliği standartları](https://support.google.com/googleplay/android-developer/answer/14747720).** Play Console bir sayfa adresi, uygulama içi şikâyet yolu, yasalara uyma beyanı ve sorumlu bir kişi ister.
   - Sayfa: `https://karsi-sandalye.onrender.com/cocuk-guvenligi`. **Henüz yayında değil**, `cocuk-guvenligi` dalında bekliyor. Başvurudan önce site sahibine haber ver, o yayına alacak; açıldığını görmeden gönderme. Uygulamadaki "Kurallar" bölümü de bu adresi açıyor.
   - Sorumlu kişi: adı ve iletişim bilgisi Play Console'a yazılır. Gerçekten yanıt verecek biri olmalı.
   - Beyanlar doğru olmalı: sayfada yazanları gerçekten yapacağız.

## Gönderirken yapılacaklar

- [ ] Hesap kişiselse ve 13 Kasım 2023'ten sonra açıldıysa: **en az 12 kişiyle, aralıksız 14 gün kapalı test**, sonra yayın izni başvurusu.
- [ ] Yeni kişisel hesapta gerçek bir Android telefonla cihaz doğrulaması.
- [ ] Mağazada geliştiricinin doğrulanmış yasal adı ve e-postası görünür; hesap türüne göre adres bilgisi de görünebilir. Destek adresi olarak `karsisandalye@gmail.com` yaz.
- [ ] Kategori **Eğitim**. Sosyal ya da Arkadaşlık seçme.
- [ ] İçerik derecelendirme anketinde kullanıcıların birbirine yazabildiğini **evet** olarak belirt.
- [ ] Uygulama erişimi bölümüne giriş gerekmediğini ve deneme için `Yayin Kontrol 1` okulunu yaz.
- [ ] Reklam yok, uygulama içi satın alma yok.
- [ ] Veri güvenliği formu aşağıdaki tabloyla aynı olsun.
- [ ] 15 Şubat 2027'de başlayan [bellek kullanımı şartını](https://support.google.com/googleplay/android-developer/answer/18852573) kapalı testte Play Console'dan izle; henüz ölçmedik.

### Veri güvenliği formu

| Veri türü | Toplanıyor | Paylaşılıyor | Amaç |
|---|---|---|---|
| Diğer uygulama içi mesajlar (mola sohbeti) | Evet | Hayır | Uygulama işlevi |
| Kullanıcıların oluşturduğu diğer içerik (okul, ders, hedef, ipucu) | Evet | Hayır | Uygulama işlevi |
| Cihaz kimliği ya da diğer kimlikler (uygulamanın ürettiği rastgele kodlar) | Evet | Hayır | Uygulama işlevi; dolandırıcılığı önleme, güvenlik |
| Uygulama etkileşimleri (günlük toplam sayılar) | Evet | Hayır | Analiz |

- Aktarımda şifreleniyor: **evet**
- Kullanıcı silinmesini isteyebilir: **evet**, `karsisandalye@gmail.com`
- Mesajları 10 dakika bellekte tuttuğumuz ve şikâyette kayda geçirdiğimiz için "geçici işleme" seçeneğini işaretleme.

## Risk

Apple'ın tersine Google bu tür uygulamaları doğrudan dışlamıyor, şartlara bağlıyor. Yine de inceleme sonucu garanti değildir. Yazışmalar kötüye kullanılır ve şikâyetler yanıtsız kalırsa uygulama kaldırılabilir.
