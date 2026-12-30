# Apple'ın zorunlu şartları

Kaynak: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (16 Ekim 2026 sürümü) ve [Upcoming Requirements](https://developer.apple.com/news/upcoming-requirements/). 30 Aralık 2026'da okundu. Göndermeden önce değişen bir şey var mı diye yeniden bak.

## Uygulamada hazır olanlar

| Kural | Ne istiyor | Bizde |
|---|---|---|
| 1.2 | Uygunsuz içeriği süzme | Sunucudaki süzgeç: küfür, tehdit, cinsel içerik, numara, bağlantı |
| 1.2 | Şikâyet yolu | Masada "Şikâyet et ya da engelle" |
| 1.2 | Rahatsız eden kişiyi engelleme | Kalıcı engel |
| 1.2, 1.5 | Uygulama içinde kolay bulunan iletişim bilgisi | Ana ekranda "Bize ulaş" |
| 5.1.1 (i) | Gizlilik sayfası bağlantısı uygulamanın içinde | Kuralları kabul ekranında ve "Bilgilerime ne oluyor?" penceresinde |
| 5.1.1 (ii) | Veri için onay ve onayı kolayca geri çekme | "Kabul ediyorum" ve "Onayımı geri çek ve bilgilerimi sil" |
| 5.1.1 (v) | Hesap gerekmiyorsa girişsiz kullanım | Hesap yok |
| 4.5.4 | Bildirim izni şart olmamalı | İzin verilmese de çalışır |
| Gizlilik bildirimi | Toplanan verinin pakette yazması | `ios/Runner/PrivacyInfo.xcprivacy` |
| iOS sürümü | En az iOS 13 hedefi | iOS 13 |

## "Apple ile devam et" neden yok?

Kural 4.8, yalnızca Google, Facebook gibi **başka bir şirketin girişini** kullanan uygulamalardan gizliliği koruyan eşdeğer bir giriş seçeneği ister. Apple ile giriş bu şartı karşılar. Bizde hesap olmadığı için kural bizi bağlamaz. Kural 5.1.1 (v) de hesaba dayalı bir özellik yoksa uygulamanın girişsiz kullanılmasını ister.

İleride Google ile giriş eklenirse aynı sürümde şunlar da gerekir: Apple ile giriş (ya da eşdeğeri) ve uygulama içinden hesap silme.

## Gönderirken yapılacaklar

- [ ] Xcode 26 ya da daha yenisi ve iOS 26 SDK ile derle.
- [ ] Gerçek iPhone'da dene; çöken uygulama reddedilir (2.1).
- [ ] App Store Connect'te gizlilik adresi: `https://karsi-sandalye.onrender.com/gizlilik`
- [ ] Destek adresi (Support URL) olarak da aynı sayfayı yaz; iletişim e-postası orada görünüyor.
- [ ] Yaş sorularını doğru yanıtla: mesajlaşma **var**, kullanıcıların yazdığı içerik **var**. Uygulama 18 yaş ve üzeri için; daha yüksek yaş seçme alanında 18+ seç.
- [ ] Gizlilik soruları aşağıdaki tabloyla aynı olsun.
- [ ] Yalnızca Türkiye'de yayınla. Avrupa Birliği ülkeleri seçilirse satıcı (DSA) beyanı istenir; satıcı sayılan kişinin adresi, telefonu ve e-postası mağazada görünür.
- [ ] İnceleme notunu [`magaza-metinleri.md`](magaza-metinleri.md) içinden ekle. İnceleme süresince site açık olmalı.
- [ ] Şikâyetlere her gün bakacak kişi belli olsun. Kural 1.2 zamanında yanıt istiyor. Şikâyet gelince site sahibinin telefonuna bildirim gider, ayrıntı Render kaydındadır.
- [ ] Bireysel geliştirici hesabında mağazada hesap sahibinin yasal adı görünür. Bunu baştan bil.

### Gizlilik soruları (App Privacy)

| Veri türü | Amaç | Kişiye/telefona bağlı | İzleme |
|---|---|---|---|
| Emails or Text Messages (mola sohbeti; şikâyette kayda geçer) | App Functionality | Evet | Hayır |
| Other User Content (okul, ders, hedef, ipucu) | App Functionality | Evet | Hayır |
| Device ID (uygulamanın ürettiği rastgele kodlar) | App Functionality | Evet | Hayır |
| Product Interaction (günlük toplam sayılar) | Analytics | Hayır | Hayır |

## En büyük risk

Kural 1.2, "rastgele ya da anonim sohbet" için kullanılan uygulamaların App Store'a ait olmadığını ve haber verilmeden kaldırılabileceğini söylüyor. Biz bunun ders sayacı olduğunu, sohbetin yalnızca molada ve iki taraf isterse açıldığını anlatıyoruz. **Yine de reddedilebilir.** Bütün maddeleri tamamlamak kabul garantisi vermez.

Reddedilirse ilk seçenek: iPhone sürümünde serbest yazışmayı kaldırıp yalnızca hazır işaretleri ve çıkartmaları bırakmak. Bu, uygulamayı "anonim sohbet" olmaktan çıkarır.
