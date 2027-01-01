# Karşı Sandalye: iPhone ve Android uygulaması

Flutter ile yazıldı (3.44.6). Site ile aynı sunucuya bağlanır, bu yüzden sitedeki ve uygulamadaki öğrenciler aynı havuzda eşleşir. Sunucuda değişiklik gerekmez.

Aynı kod iki telefonda da çalışır.

# Nerede ne var

| Ne | Yeri |
|---|---|
| Uygulamanın kodu | `uygulama/` (bu klasör) |
| Mağaza yazıları, inceleme notu, veri beyanı | [`magaza/magaza-metinleri.md`](../magaza/magaza-metinleri.md) |
| Apple'ın zorunlu şartları, madde madde | [`magaza/apple-kurallari.md`](../magaza/apple-kurallari.md) |
| Google Play'in zorunlu şartları, madde madde | [`magaza/play-kurallari.md`](../magaza/play-kurallari.md) |
| **Bütün resimler tek sayfada**: simge, kapak, ekran görüntüleri | [`magaza/README.md`](../magaza/README.md) |
| App Store görüntüleri (1290 x 2796) | [`magaza/appstore/`](../magaza/appstore) |
| Google Play görüntüleri, simge, kapak | [`magaza/play/`](../magaza/play) |
| Karekod, afiş, yapışkan not | [`karekod/`](../karekod) |
| Gizlilik sayfası (yayında: `/gizlilik`) | `gizlilik.html` |
| Sitenin ve sunucunun kodu | `sunucu.py`, `suzgec.py`, `index.html` |

Hepsini almak için: `git clone -b iphone-uygulamasi https://github.com/enestekis/karsi-sandalye.git`

# Çalışma kuralları

- **`main` dalına doğrudan gönderme.** `main`'e giren her şey birkaç dakika içinde canlı siteye çıkar ve o an açık olan masaları kapatır. Değişikliğini kendi dalında yap, sonra "pull request" aç.
- Bu depo **herkese açık**. İmza dosyası (`.jks`, `.p12`, `.mobileprovision`), `key.properties`, `.env`, şifre, mağaza hesabı bilgisi ve gerçek kişilere ait e-posta ya da ekran görüntüsü koyma. Bir şey yanlışlıkla girerse silmek yetmez, geçmişte kalır: şifreyi ya da anahtarı hemen değiştir.
- Derlenmiş paketleri de (`.apk`, `.aab`, `.ipa`) koyma; içlerinde derleyen bilgisayarın kullanıcı adı kalabilir.
- Mağazaya bu deponun bağlantısını yazma. Site bağlantısı olarak `https://karsi-sandalye.onrender.com` kullan.

| | Durum |
|---|---|
| Android | Derlendi; Android sanal telefonda siteyle eşleşme, bildirim denendi. Şikâyet penceresi ve kalıcı engel sonradan eklendi, otomatik testlerden geçti. Gerçek telefonda açılmadı. `test/buyuk_yazi_test.dart` bütün ekranları üç genişlikte ve dört yazı boyunda dener. |
| iPhone | **Henüz bir Mac'te derlenmedi, gerçek iPhone'da açılmadı.** İlk iş bu. |

# iPhone

## 1. Mac'te açma

Gerekenler: Xcode 26 ya da daha yenisi (Apple eskisiyle yapılan paketi almıyor) ve Flutter 3.44.6 ya da daha yenisi.

```
flutter pub get
open ios/Runner.xcworkspace
```

Xcode'da `Runner` > `Signing & Capabilities` bölümünde kendi takımını seç. Paket adı `com.karsisandalye.app`; alınmışsa değiştir. Paket adı mağazaya ilk yüklemeden sonra değiştirilemez.

## 2. Telefonda deneme

```
flutter run --release
```

Bu, canlı siteye bağlanır. Okul olarak listeden seçmek yerine **`Yayin Kontrol abc`** yaz: bu adla başlayan okullar gerçek öğrencilerle eşleşmez ve sayılara girmez. Bir yanda uygulama, öbür yanda sitede aynı adı yazınca ikisi eşleşir.

Telefonda özellikle bakılacaklar (bilgisayarda denenemedi):

- Süre bitince, telefon kilitliyken bildirim geliyor mu?
- Beklerken ekran açık kalıyor mu?
- "Şikâyet et ya da engelle" penceresi rahat kullanılıyor mu? (Denerken `Yayin Kontrol` okulunu seç; kayda `DENEME-SIKAYETI` olarak düşer)
- Klavye açıkken mesaj kutusu görünüyor mu?
- VoiceOver ile düğmeler okunuyor mu?

## 3. Mağaza paketi

```
flutter build ipa
```

Şikâyetler siteyle aynı yere düşer: sunucu kaydında `SIKAYET` satırı. Site sahibinin telefonuna yalnızca şikâyet sayısını söyleyen bir bildirim gider (ntfy, Render'daki `BILDIRIM_ADRESI`); ayrıntı Render kaydındadır. Adres şifre gibidir, depoya yazma. Şikâyetlere kimin bakacağı yine de belli olmalı. Apple rastgele eşleşmeli sohbetlerde şikâyetlere zamanında yanıt ister (Guideline 1.2).

Her yeni yüklemede `pubspec.yaml` içindeki `version` artmalı (`1.0.0+1` > `1.0.0+2`).

# Android

Gerekenler: Android Studio (Android SDK 36) ve Flutter 3.44.6 ya da daha yenisi. Windows, Mac ya da Linux olur.

## 1. Telefonda deneme

```
flutter pub get
flutter run --release
```

Yukarıdaki `Yayin Kontrol abc` notu burada da geçerli.

Android 14 ve sonrasında bildirimin tam zamanında gelmesi için kullanıcının ayrı bir izin vermesi gerekir. İzin yoksa Android 25 dakikalık sürenin bildirimini 19 dakikaya kadar geciktirebilir (sanal telefonda ölçüldü). Bu yüzden masaya oturunca en üstte nedenini söyleyen bir not ve "Ayarı aç" düğmesi çıkar. "Şimdi değil" denirse altta küçük bir düğme kalır. Samsung ve Xiaomi gibi telefonlarda pil tasarrufu açıkken bildirimi ayrıca dene.

## 2. Mağaza imzası

Bir kez yapılır:

```
keytool -genkey -v -keystore android/magaza.jks -keyalg RSA -keysize 2048 -validity 10000 -alias magaza
```

Sonra `android/key.properties` dosyasını oluştur:

```
storeFile=magaza.jks
storePassword=...
keyAlias=magaza
keyPassword=...
```

Bu iki dosyayı **GitHub'a koyma** (`.gitignore` engelliyor) ve güvenli bir yerde yedekle.

## 3. Mağaza paketi

```
flutter build appbundle
```

Çıkan dosya: `build/app/outputs/bundle/release/app-release.aab`. `key.properties` yoksa paket deneme anahtarıyla imzalanır ve Play Store kabul etmez.

`flutter_local_notifications` 23 ve sonrası Android SDK 37 ister; o yüzden 22'de bırakıldı.

# Yayından önce eksik olanlar

- [Apple](../magaza/apple-kurallari.md) ve [Google Play](../magaza/play-kurallari.md) kontrol listelerindeki açık maddeler
- KVKK için veri sorumlusunun kim olarak yazılacağı ve metnin bir hukukçuya gösterilmesi
- iPhone derlemesi ve gerçek telefonlarda deneme

# Dosyalar

| Dosya | İşi |
|---|---|
| `lib/sunucu.dart` | Sunucuyla konuşma |
| `lib/masa.dart` | Masanın durumu, eşitleme, bildirim zamanı |
| `lib/ekranlar.dart` | Form, bekleme, masa, mola, son ekranları |
| `lib/okul.dart` | Okul arama |
| `lib/rehber.dart` | İlk açılış ve kurallar |
| `lib/metinler.dart` | Kurallar, gizlilik metni, hazır yazılar |
| `lib/cihaz.dart` | Bildirim, ekranı açık tutma, titreşim |

# Testler

```
flutter test test/birim_test.dart
```

Uçtan uca test için sitenin deposunda `python sunucu.py --port 8141 --hiz 4` açıkken (Windows'ta önce `PYTHONIOENCODING=utf-8` ayarla, yoksa şikâyet adımı hata verir):

```
flutter test test/ucdan_uca_test.dart --dart-define=SUNUCU=http://127.0.0.1:8141
```
