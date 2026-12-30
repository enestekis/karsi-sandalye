# Karşı Sandalye

Kütüphanede yalnız çalışan öğrencileri, aynı anda çalışan biriyle anonim olarak aynı masaya oturtan küçük bir site.

**Site:** https://karsi-sandalye.onrender.com (boş kaldığında uyur, ilk açılış bir dakika sürebilir)

## Nasıl çalışır?

- Okulunu, dersini ve ne kadar çalışacağını yazarsın; aynı okuldan biriyle eşleşirsin.
- Okulunda kimse yoksa ve iki taraf da istediyse başka okuldan biriyle eşleşirsin.
- Süre ortaktır. Çalışırken mesajlaşma yoktur, sohbet yalnızca moladadır.
- Aynı okuldaysanız ve ikiniz de isterseniz birbirinize küçük bir tanışma ipucu bırakırsınız.

## Gizlilik

Ad, e-posta ve konum istenmez. Yazılanlar yalnızca bellekte durur ve iş bitince en geç 10 dakika içinde silinir; tek istisna şikâyettir. Telefon numarası, kullanıcı adı, bağlantı, küfür, tehdit ve cinsel içerik yazılması engellenmeye çalışılır. Ayrıntısı sitede `/gizlilik` sayfasında.

## Şikâyetler

Biri şikâyet edince sunucu kaydına `SIKAYET` ile başlayan tek satır düşer: neden, karşıdakinin o masada yazdıkları ve cihaz kodu (`kod`). Render panelinde kayıtlarda `SIKAYET` diye ara. **Kendiliğinden haber gelmez, düzenli bakmak gerekir**; Render'ın ücretsiz çalışma alanında kayıtlar 7 gün durur.

Bir cihazı uzaklaştırmak için `kod` değerini Render'da `YASAKLI_KODLAR` değişkenine ekle (virgülle ayır). Tarayıcı verisini silen kişi yeni kod alır; hesap olmadığı için bunun kesin çözümü yoktur.

Gizlilik sayfasındaki ad ve adres `VERI_SORUMLUSU` ile `ILETISIM_EPOSTA` değişkenlerinden gelir.

## Çalıştırma

Python 3.14 yeterli, ek paket gerekmez:

```
python sunucu.py
```

Testler: `python -m unittest`

Sonra http://localhost:8000 adresini aç. `--ag` aynı ağdaki telefonlara açar, `--hiz 60` denemek için zamanı hızlandırır.

## Güvenlik açığı bulursan

Lütfen herkese açık bir "issue" yazma. Deponun **Security** sekmesindeki **Report a vulnerability** ile özel olarak bildir.

## Yazı tipleri

`yazi/` klasöründeki Atkinson Hyperlegible ve Zilla Slab, SIL Open Font License ile dağıtılır; lisansları aynı klasördedir.
