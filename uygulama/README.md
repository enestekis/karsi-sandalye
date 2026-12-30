# Karşı Sandalye: iPhone ve Android uygulaması

Flutter ile yazıldı (3.44.6). Site ile aynı sunucuya bağlanır, bu yüzden sitedeki ve uygulamadaki öğrenciler aynı havuzda eşleşir. Sunucuda değişiklik gerekmez.

Aynı kod iki telefonda da çalışır.

| | Durum |
|---|---|
| Android | Derlendi; Android sanal telefonda siteyle eşleşme, bildirim ve şikâyet e-postası denendi. Gerçek telefonda açılmadı. |
| iPhone | **Henüz bir Mac'te derlenmedi, gerçek iPhone'da açılmadı.** İlk iş bu. |

# iPhone

## 1. Mac'te açma

Gerekenler: Xcode ve Flutter 3.44.6 ya da daha yenisi.

```
flutter pub get
open ios/Runner.xcworkspace
```

Xcode'da `Runner` > `Signing & Capabilities` bölümünde kendi takımını seç. Paket adı `com.karsisandalye.app`; alınmışsa değiştir. Paket adı mağazaya ilk yüklemeden sonra değiştirilemez.

## 2. Telefonda deneme

```
flutter run --release --dart-define=DESTEK=destek@ornek.com
```

Bu, canlı siteye bağlanır. Okul olarak listeden seçmek yerine **`Yayin Kontrol abc`** yaz: bu adla başlayan okullar gerçek öğrencilerle eşleşmez ve sayılara girmez. Bir yanda uygulama, öbür yanda sitede aynı adı yazınca ikisi eşleşir.

Telefonda özellikle bakılacaklar (bilgisayarda denenemedi):

- Süre bitince, telefon kilitliyken bildirim geliyor mu?
- Beklerken ekran açık kalıyor mu?
- "Şikâyet et" e-posta uygulamasını açıyor mu?
- Klavye açıkken mesaj kutusu görünüyor mu?
- VoiceOver ile düğmeler okunuyor mu?

## 3. Mağaza paketi

```
flutter build ipa --dart-define=DESTEK=destek@ornek.com
```

`DESTEK` **boş bırakılmamalı**: boşsa "Şikâyet et" düğmesi hiç görünmez ve Apple rastgele eşleşmeli sohbetlerde şikâyet yolu ister (Guideline 1.2). Kurallar ekranında "bildirimlere 24 saat içinde bakılır" yazıyor; adrese gerçekten bakılmalı.

Her yeni yüklemede `pubspec.yaml` içindeki `version` artmalı (`1.0.0+1` > `1.0.0+2`).

# Android

Gerekenler: Android Studio (Android SDK 36) ve Flutter 3.44.6 ya da daha yenisi. Windows, Mac ya da Linux olur.

## 1. Telefonda deneme

```
flutter pub get
flutter run --release --dart-define=DESTEK=destek@ornek.com
```

Yukarıdaki `Yayin Kontrol abc` notu burada da geçerli.

Android 14 ve sonrasında bildirimin tam zamanında gelmesi için kullanıcının ayrı bir izin vermesi gerekir. İzin yoksa masada "Bildirim gecikebilir. Tam zamanında gelsin" düğmesi çıkar ve ilgili ayarı açar. Samsung ve Xiaomi gibi telefonlarda pil tasarrufu açıkken bildirimi ayrıca dene.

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
flutter build appbundle --dart-define=DESTEK=destek@ornek.com
```

Çıkan dosya: `build/app/outputs/bundle/release/app-release.aab`. `key.properties` yoksa paket deneme anahtarıyla imzalanır ve Play Store kabul etmez.

`flutter_local_notifications` 23 ve sonrası Android SDK 37 ister; o yüzden 22'de bırakıldı.

# Yayından önce eksik olanlar

- Destek e-postası
- İnternette duran bir gizlilik sayfası (iki mağaza da bağlantı ister)
- Gerçek uygulamadan alınmış mağaza görüntüleri (şimdiki görseller siteden)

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

Uçtan uca test için sitenin deposunda `python sunucu.py --port 8141 --hiz 4` açıkken:

```
flutter test test/ucdan_uca_test.dart --dart-define=SUNUCU=http://127.0.0.1:8141
```
