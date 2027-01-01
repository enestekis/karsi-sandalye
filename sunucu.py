"""Karşı Sandalye - anonim kütüphane çalışma arkadaşı.

Çalıştır:  python sunucu.py          (yalnızca bu bilgisayar)
           python sunucu.py --ag     (aynı Wi-Fi'daki telefonlar da girebilir)
           python sunucu.py --hiz 60 (deneme: 25 dakika 25 saniyede geçer)

Kullanıcıların yazdığı hiçbir şey diske yazılmaz. Sunucu kaydına kurulan masa sayısı ve günlük adım sayıları düşer;
tek istisna şikâyettir: biri şikâyet ederse karşısındakinin o masada yazdıkları incelenmek üzere kayda geçer (sikayet_yaz).
Bir istisna: "Biri gelince haber ver" diyenin bildirim adresi ve okulu, bildirim gidene kadar, en çok 24 saat bellekte durur.
Kalanlar işi bitince en geç 10 dakikada silinir: mesajlar yazıldıktan, masa kapandıktan, bekleyen kişi görünmez olduktan 10 dakika sonra.

Ortam değişkenleri (hepsi isteğe bağlı):
  ILETISIM_EPOSTA    gizlilik sayfasında gösterilen iletişim adresi
  VERI_SORUMLUSU     gizlilik sayfasında gösterilen ad
  YASAKLI_KODLAR     şikâyet kaydındaki "kod" değerleri, virgülle; bu cihazlar masaya oturamaz
  BILDIRIM_ADRESI    https://ntfy.sh/<tahmin edilemeyen ad>; şikâyet gelince buraya yalnızca sayısı gönderilir
"""
import argparse
import base64
import gzip
import hashlib
import html
import ipaddress
import json
import os
import queue
import random
import re
import secrets
import socket
import sys
import threading
import time
import unicodedata
import urllib.request
from functools import lru_cache
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import webpush
from suzgec import kotu_soz_var

SAYFA = Path(__file__).with_name("index.html")
OKUL_DOSYASI = Path(__file__).with_name("universiteler.json")
GIZLILIK = Path(__file__).with_name("gizlilik.html")
BILDIRIM_KODU = Path(__file__).with_name("sw.js")
COCUK = Path(__file__).with_name("cocuk.html")       # Google Play bu sayfayı zorunlu tutuyor
SURELER = (25, 50, 90)
MOLA_DK = 10
BEKLEYEN_ZAMAN_ASIMI = 90   # arka plandaki sekmeler dakikada bir sorabiliyor
ACIK_SAYFA = 4              # bekleyen sayfa açıkken 2,5 saniyede bir sorar; bundan uzun susan sayfa arkada ya da kapalı
OKUL_ONCELIGI = 15          # saniye; başka okula geçmeden önce kendi okulundan birini bekle
MASA_SAATI = 21             # en yoğun aralığın başı, takvim bunu hatırlatır; index.html'de de yazar
HABER_BEKLE = 10            # saniye; hemen vazgeçen kişi için kimseye bildirim gitmesin
HABER_OMRU = 86400          # saniye; kullanılmayan bildirim isteği en geç bu kadar sonra silinir
HABER_GECE = range(2, 8)    # bu saatlerde bildirim gönderilmez
EN_COK_HABER = 5000         # tek adres günde en çok 4350 istek bırakabilir, liste dolmaz
SILME_SURESI = 600          # işi biten her veri en geç bu kadar sonra silinir
SUPURME_ARASI = 15
ADIM_ARASI = 300            # saniye; adım sayıları kayda en sık bu kadar arayla yazılır
EN_COK_BAGLANTI = 200
EN_UZUN_ISTEK = 30          # saniye; damla damla gönderilen istek kesilir
ENGEL_SURESI = 900          # engellenen kişi yeni sekmeyle dönmesin diye
EN_COK_KISI = 5000
SALON_YERI = 42             # ortak salonda çizilen masa sayısı; kalabalıkta kişi sayısı yine tam yazılır
MESAJ_ARASI = 0.7           # saniye
SINYALLER = {"devam", "zor", "az", "bitti"}
OYLAR = {"mola", "tur", "tanis"}
SIKAYET_NEDENLERI = ("hakaret", "cinsel", "tehdit", "yas", "diger")
EN_COK_ENGEL = 100          # bir cihazın gönderebildiği kalıcı engel sayısı; istek 4 KB'ı aşmasın
YASAKLI = {k.strip() for k in os.environ.get("YASAKLI_KODLAR", "").split(",") if k.strip()}
BILDIRIM_ADRESI = os.environ.get("BILDIRIM_ADRESI", "").strip()
BILDIRIM_ARASI = 600        # saniye; arka arkaya gelen şikâyetler tek bildirimde toplanır
CIKARTMALAR = {"selam", "kahve", "kitap", "beyin", "dayan", "uyku", "helal", "basardik"}

SIFATLAR = ["Uykusuz", "Sakin", "Dalgın", "İnatçı", "Meraklı", "Kahveli", "Sessiz",
            "Azimli", "Gözlüklü", "Telaşsız", "Düşünceli", "Gececi"]
HAYVANLAR = ["Baykuş", "Kirpi", "Tilki", "Kaplumbağa", "Karga", "Sincap", "Vaşak",
             "Leylek", "Su Samuru", "Porsuk", "Kedi", "Martı"]      # çizimleri index.html'de bu sırayla durur

kilit = threading.RLock()
kisiler = {}   # anahtar -> kişi
hiz = 1.0


def sade(metin):
    """Büyük/küçük harf, Türkçe karakter ve boşluk farklarını yok sayar."""
    metin = metin.replace("İ", "i").replace("I", "i").lower()
    metin = metin.translate(str.maketrans("ıçğöşüâîû", "icgosuaiu"))
    return " ".join("".join(c if c.isalnum() else " " for c in metin).split())


def okul_adlari():
    """Kısaltma ve "Üniversitesi"siz yazımları listedeki tam ada bağlar."""
    adlar = {}
    for o in json.loads(OKUL_DOSYASI.read_text(encoding="utf-8")):
        tam = sade(o["ad"])
        for yazim in (tam, tam.removesuffix(" universitesi"), sade(o.get("kisa", ""))):
            if yazim:
                adlar[yazim] = adlar[yazim + " universitesi"] = o["ad"]
    return adlar


OKUL_ADLARI = okul_adlari()


def temiz(veri, alan, sinir):
    deger = veri.get(alan, "")
    if not isinstance(deger, str):
        return ""
    # Yarım (surrogate), denetim ve yazı yönü karakterleri karşı tarafın ekranını bozabilir
    deger = "".join(" " if c.isspace() else c for c in deger
                    if c.isspace() or unicodedata.category(c) not in ("Cs", "Cc", "Co", "Cn")
                    and c not in "\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069")
    # Üst üste binen işaretler (zalgo) satırlardan taşıp ekranı karalayabilir
    deger = re.sub(r"([\u0300-\u036f\u0483-\u0489\u1ab0-\u1aff\u1dc0-\u1dff\u20d0-\u20e2\u20e4-\u20ff\ufe20-\ufe2f]{2})"
                   r"[\u0300-\u036f\u0483-\u0489\u1ab0-\u1aff\u1dc0-\u1dff\u20d0-\u20e2\u20e4-\u20ff\ufe20-\ufe2f]+", r"\1", deger)
    return " ".join(deger.split())[:sinir]


def secim(veri, alan, secenekler):
    deger = veri.get(alan)
    return deger if type(deger) in (str, int) and deger in secenekler else None


class Hata(Exception):
    pass


SAYI_SOZLERI = set("sifir bir iki uc dort bes alti yedi sekiz dokuz on yirmi otuz kirk elli "
                   "altmis yetmis seksen doksan yuz".split())
PLATFORM = re.compile(r"\b(instagram\w*|insta(m|n|dan|da|ya|yi|si)?|ig|snapchat\w*|snap(im|ten|chatim)?|telegram\w*|"
                      r"whatsapp\w*|whatsap\w*|wp|discord\w*|tiktok\w*|facebook\w*|twitter\w*|linkedin\w*|"
                      r"gmail|hotmail|numaram|nickim|kullanici ad\w*)\b")
ADRES = re.compile(r"@\s*\w|https?:|www\.|\b(t|wa)\.me\b|\w\.(com|net|org|gg|edu|tr)\b", re.I)
HESAP = re.compile(r"\w_|_\w|[^\W\d_]{2,}\d{2,}|[^\W\d_]{2,}\.[^\W\d_]{2,}")


def duz(metin):
    """Süslü yazımları sadeleştirir: emoji rakamlar (5️⃣) rakama, araya konan emojiler boşluğa döner."""
    metin = "".join(c for c in unicodedata.normalize("NFKC", metin)
                    if unicodedata.category(c) not in ("Cf", "Me") and not "\ufe00" <= c <= "\ufe0f")
    return "".join(" " if unicodedata.category(c) in ("So", "Sk") else c for c in metin)


def iletisim_var(metin, siki=False):
    """Telefon numarası, sosyal medya ya da adres içeriyor mu?

    siki: kullanıcı adına benzeyen sözcükleri de (ali_34, ali.veli) yakalar.
    """
    metin = duz(metin)
    if ADRES.search(metin) or PLATFORM.search(sade(metin)) or (siki and HESAP.search(metin)):
        return True
    if re.search(r"\d{7}", metin):
        return True
    # Araları boşluk, nokta ya da çizgiyle açılmış numara: 0532 123 45 67
    if any(sum(c.isdigit() for c in p) >= 9 for p in re.findall(r"\d[\d\s.()/+*-]*", metin)):
        return True
    art_arda = 0                          # "beş yüz otuz iki bir iki üç ..."
    for sozcuk in sade(metin).split():
        art_arda = art_arda + 1 if sozcuk in SAYI_SOZLERI or sozcuk.isdigit() else 0
        if art_arda >= 7:
            return True
    return False


def iletisimsiz(metin, siki=False):
    if iletisim_var(metin, siki):
        raise Hata("Telefon numarası, kullanıcı adı ya da bağlantı yazılamıyor. Bunu çıkarıp yeniden dene.")
    return metin


def uygun(metin, siki=False):
    """Karşı tarafın göreceği her serbest yazı buradan geçer."""
    if kotu_soz_var(metin):
        raise Hata("Küfür, tehdit ya da cinsel içerik yazılamıyor. Bunu çıkarıp yeniden dene.")
    return iletisimsiz(metin, siki)


def cihaz_kodu(cihaz):
    """Cihazdaki rastgele anahtarın geri döndürülemeyen özeti; kalıcı engel ve şikâyet bununla çalışır.

    Sunucu özeti kişinin kaydıyla birlikte siler. Engel listesi engelleyenin cihazında durur.
    """
    if not isinstance(cihaz, str) or not re.fullmatch(r"[0-9a-f]{32}", cihaz):
        cihaz = secrets.token_hex(16)     # eski sayfa ya da kapalı depolama: yalnızca bu kayıt için geçerli
    return hashlib.blake2b(cihaz.encode(), person=b"karsi-sandalye", digest_size=8).hexdigest()


def aktif_mi(k):
    return time.time() - k["gorulme"] < BEKLEYEN_ZAMAN_ASIMI


def es(k):
    m = k["masa"]
    return next(x for x in m["kisiler"] if x is not k)


def ilerlet(m):
    """Süresi dolan evreyi bir sonrakine taşır."""
    if m["evre"] in ("calisma", "mola") and time.time() >= m["bitis"]:
        if m["evre"] == "calisma":
            molaya_gec(m)
        else:
            kapat(m, "bitti")


def kapat(m, evre):
    """Kapanan masanın sohbeti artık gösterilmez; kalan kişi şikâyet edebilsin diye en geç SILME_SURESI sonra silinir."""
    m.update(evre=evre, sinyaller={})
    m.setdefault("kapanis", time.time())


def molaya_gec(m):
    m.update(evre="mola", bitis=time.time() + MOLA_DK * 60 / hiz, tur=m["tur"] + 1)
    m["oylar"]["mola"].clear()


def calismaya_gec(m):
    m.update(evre="calisma", bitis=time.time() + m["dakika"] * 60 / hiz, sinyaller={})
    m["oylar"]["tur"].clear()


def deneme_mi(okul_key):
    """Yayın kontrolü için kullanılan okul; gerçek öğrencilerle eşleşmez, sayılmaz."""
    return okul_key.replace(" ", "").startswith("yayinkontrol")


def engelli_mi(k, a):
    """k, a'yı engelledi mi? Cihaz kodu kalıcıdır; tarayıcı verisini silip hemen dönen de izinden tanınır."""
    an = k["engelli_iz"].get(a["iz"])
    return a["kod"] in k["engelli"] or an is not None and 0 <= a["dogus"] - an < ENGEL_SURESI


def terk_mi(a):
    return time.time() - a["gorulme"] > ACIK_SAYFA


def kendisi_mi(k, a):
    """a, k'nin kendi bıraktığı masa olabilir mi? Başka tarayıcıdan dönen kişi yalnızca ağından tanınır.

    Aynı ağdaki gerçek öğrenci engellenmez: sayfası yeniden sorduğu anda eşleşir.
    Haber isteyip çıkan kişi bilerek susar, ona bildirim gider.
    """
    return a["kod"] == k["kod"] or a["ag"] == k["ag"] and terk_mi(a) and a["kod"] not in haberler


def eslestir(k):
    adaylar = [a for a in kisiler.values()
               if a is not k and a["durum"] == "bekliyor" and aktif_mi(a)
               and deneme_mi(a["okul_key"]) == deneme_mi(k["okul_key"])
               and not kendisi_mi(k, a) and not engelli_mi(k, a) and not engelli_mi(a, k)]
    ayni_okul = [a for a in adaylar if a["okul_key"] == k["okul_key"]]
    # Başka okul yalnızca iki taraf da istediyse ve biri bir süredir bekliyorsa
    adaylar = ayni_okul or [a for a in adaylar if a["baska"] and k["baska"]
                            and time.time() - min(a["bekleme"], k["bekleme"]) >= OKUL_ONCELIGI]
    if not adaylar:
        return
    # Önce aynı ders, sonra aynı tarz, sonra yakın süre, sonra en uzun bekleyen
    a = min(adaylar, key=lambda a: (a["ders_key"] != k["ders_key"], a["tarz"] != k["tarz"],
                                    abs(a["dakika"] - k["dakika"]), a["bekleme"]))
    if a["rumuz"] == k["rumuz"]:
        k["rumuz"] = rumuz_uret(a["rumuz"])
    m = {"kisiler": [a, k], "dakika": min(a["dakika"], k["dakika"]), "tur": 0,
         "sohbet": a["tarz"] == k["tarz"] == "sohbet", "mesajlar": [], "sinyaller": {},
         "oylar": {o: set() for o in OYLAR}, "ipuclari": {}, "bildirildi": False,
         "baska_okul": not ayni_okul,
         # Masadan kalkan kişinin kaydı silinir; şikâyet için yazdıkları masayla birlikte durur
         "yazilan": {x["id"]: {"okul": x["okul"], "ders": x["ders"], "hedef": x["hedef"]} for x in (a, k)}}
    calismaya_gec(m)
    for x in (a, k):
        x.update(durum="masada", masa=m)
        kisi_adimi(x, "eslesen")
        haber_yolla(x["kod"])             # bildirim isteyip sayfadan yeni çıkan kişi de eşleşebilir
    masayi_say(k["okul_key"])


masa_sayaci = {"gun": None, "sayi": 0}


def masayi_say(okul_key):
    """Her yeni masa için sunucu kaydına tek satır yazar; bunu yalnızca Render hesabının sahibi görür.

    Sayı bellekte dursa sunucu uyuyunca kaybolurdu. Satırda okul, kişi ya da saat yoktur.
    """
    if deneme_mi(okul_key):
        print("DENEME-MASASI (sayilmaz)", flush=True)
        return
    gun = time.strftime("%Y-%m-%d", time.gmtime(time.time() + 3 * 3600))      # Türkiye saati
    if masa_sayaci["gun"] != gun:
        masa_sayaci.update(gun=gun, sayi=0)
    masa_sayaci["sayi"] += 1
    print(f"YENI-MASA {gun} | sunucu acildigindan beri bugun {masa_sayaci['sayi']}. masa", flush=True)


# İnsanların nerede vazgeçtiğini gösteren günlük sayılar: siteyi açan, formu doldurmaya başlayan,
# masaya oturan, 1 dakika bekleyen, eşleşen. Kimin olduğu tutulmaz, yalnızca toplam artar.
# Son ikisi: "biri gelince haber ver" diyen kişi ve gönderilen bildirim sayısı.
ADIMLAR = ("acan", "baslayan", "oturan", "bekleyen", "eslesen", "haber_isteyen", "haber_giden")
SAYFA_ADIMLARI = ADIMLAR[:2]           # bunları sayfa bildirir, kalanını sunucu kendisi bilir
adimlar = {"gun": None, "yazildi": 0.0, "degisti": False, **dict.fromkeys(ADIMLAR, 0)}


def adimlari_yaz(zorla=False):
    """Tek tek değil, toplu yazar: kayıttan bir kişinin ne zaman ne yaptığı çıkarılamasın."""
    if adimlar["degisti"] and (zorla or time.time() - adimlar["yazildi"] >= ADIM_ARASI):
        adimlar.update(yazildi=time.time(), degisti=False)
        print(f"ADIMLAR {adimlar['gun']} | sunucu acildigindan beri bugun: "
              + ", ".join(f"{a} {adimlar[a]}" for a in ADIMLAR), flush=True)


def adim_say(ad):
    gun = time.strftime("%Y-%m-%d", time.gmtime(time.time() + 3 * 3600))      # Türkiye saati
    if adimlar["gun"] != gun:
        adimlari_yaz(zorla=True)       # biten günün son sayıları kaybolmasın
        adimlar.update(dict.fromkeys(ADIMLAR, 0), gun=gun)
    adimlar[ad] += 1
    adimlar["degisti"] = True


def kisi_adimi(k, ad):
    """Aynı kişi yeniden otursa da her adımda bir kez sayılır; yayın denemeleri sayılmaz."""
    if ad not in k["adimlar"] and not deneme_mi(k["okul_key"]):
        k["adimlar"].add(ad)
        adim_say(ad)


def rumuz_uret(haric=None):
    while True:
        r = f"{random.choice(SIFATLAR)} {random.choice(HAYVANLAR)}"
        if r != haric:
            return r


def kalk(k):
    if k["masa"]:
        kapat(k["masa"], "ayrildi")
    for alan in ("okul", "okul_key", "ders", "ders_key", "hedef", "dakika", "tarz", "baska", "rumuz", "son_mesaj", "haber", "yer"):
        k.pop(alan, None)
    k.update(durum="disarida", masa=None)


def supur():
    simdi = time.time()
    for anahtar, k in list(kisiler.items()):
        m = k["masa"]
        if m:
            ilerlet(m)
            m["mesajlar"] = [x for x in m["mesajlar"] if simdi - x["an"] < SILME_SURESI]
            # Açık masada telefonu kilitli olan silinmez; süre masa kapanınca başlar
            son = m.get("kapanis", simdi)
        else:
            son = k["gorulme"]
        if simdi - son >= SILME_SURESI:
            if m:
                m["ipuclari"].clear()
            k["masa"] = None
            del kisiler[anahtar]
    for kod, h in list(haberler.items()):
        if simdi - h["an"] >= HABER_OMRU:
            del haberler[kod]
    for tablo, sure in ((kovalar, 120), (kisi_kovalari, 120), (yeni_kovalari, SILME_SURESI), (haber_kovalari, SILME_SURESI),
                        (dosya_kovalari, SILME_SURESI), (api_kovalari, SILME_SURESI)):
        for ad, (_, an) in list(tablo.items()):
            if simdi - an >= sure:
                del tablo[ad]


def surekli_supur():
    while True:
        time.sleep(SUPURME_ARASI)
        with kilit:
            supur()
            adimlari_yaz()
        for istek, an in list(acik_baglantilar.items()):
            if time.time() - an > EN_UZUN_ISTEK:
                try:
                    istek.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass


# ---- hız sınırları ----
# IP adresi saklanmaz: her açılışta değişen gizli bir tuzla özetlenir, son istekten en geç 10 dakika sonra silinir.
# Sınırlar geniş, çünkü bir kütüphanedeki herkes aynı IP'den görünebilir.
TUZ = secrets.token_bytes(16)
kovalar = {}
kisi_kovalari = {}
yeni_kovalari = {}                     # bir adresin açtığı yeni kayıtlar
acik_baglantilar = {}                  # bağlantı -> başlangıç


def izin(tablo, ad, saniyede, birikim, miktar=1):
    simdi = time.time()
    kalan, an = tablo.get(ad, (birikim, simdi))
    kalan = min(birikim, kalan + (simdi - an) * saniyede)
    tablo[ad] = (kalan - miktar if kalan >= miktar else kalan, simdi)
    return kalan >= miktar


# ---- veri kotası ----
# Render'da aylık 5 GB aşılırsa, hesapta kart varsa ücret çıkar. Site bu bütçeyi aşacak yanıtı
# göndermez, bağlantıyı kapatır: saldırı faturaya değil, en fazla geçici duraklamaya yol açar.
AYLIK_KOTA = float(os.environ.get("AYLIK_KOTA_GB", 20)) * 1e9
KOTA_BIRIKIM = AYLIK_KOTA / 10
YANIT_EKI = 900                        # başlıklar ve bağlantı için yanıt başına pay
kota = {"site": (KOTA_BIRIKIM, time.time())}     # yeniden başlayınca dolu başlar: kalabalıktan hemen önce yayın yapılabilir
haber_kovalari = {}                    # bir adresin bildirim istekleri
dosya_kovalari = {}                    # bir adresin sayfa ve yazı tipi indirmeleri
api_kovalari = {}                      # bir adresin diğer yanıtları; reddedilen istekler de buradan düşer
# Birikimler 10 dakikada dolar: kayıt o sürede silindiği için bekleyip baştan başlamak kazandırmaz
DOSYA_HIZI, API_HIZI = 60_000, 75_000  # bayt/saniye


def kota_izni(bayt):
    return izin(kota, "site", AYLIK_KOTA / (30 * 86400), KOTA_BIRIKIM, bayt + YANIT_EKI)


# ---- istekler ----

def otur(veri, k, iz=b"", ag=b""):
    kod = cihaz_kodu(veri.get("cihaz"))
    if kod in YASAKLI:
        raise Hata("Şikâyetler nedeniyle bu cihazdan masaya oturulamıyor. İtiraz için gizlilik sayfasındaki adrese yaz.")
    engeller = veri.get("engeller")
    engeller = {e for e in engeller[-EN_COK_ENGEL:] if isinstance(e, str) and re.fullmatch(r"[0-9a-f]{16}", e)} \
        if isinstance(engeller, list) else set()
    okul, ders = temiz(veri, "okul", 80), temiz(veri, "ders", 40)
    okul = OKUL_ADLARI.get(sade(okul), okul)
    if len(sade(okul)) < 3:
        raise Hata("Okulunun adını yaz.")
    if not sade(ders):
        raise Hata("Hangi derse çalıştığını yaz.")
    if sade(okul) not in OKUL_ADLARI:
        uygun(okul)                       # başka okuldan eşleşen kişi bunu görür
    hedef = uygun(temiz(veri, "hedef", 90))
    uygun(ders)
    if secim(veri, "dakika", SURELER) is None or secim(veri, "tarz", ("sessiz", "sohbet")) is None:
        raise Hata("Süre ve mola tercihini seç.")
    if veri.get("onay") is not True:
        raise Hata("Devam etmek için kütüphanede ve 18 yaşından büyük olduğunu onayla.")
    if k is None:
        if len(kisiler) >= EN_COK_KISI:
            raise Hata("Site şu an çok kalabalık. Birkaç dakika sonra yeniden dene.")
        k = {"anahtar": secrets.token_urlsafe(24), "id": secrets.token_hex(8), "engelli": set(), "adimlar": set(),
             "engelli_iz": {}, "iz": iz, "kod": kod, "dogus": time.time(), "masa": None, "durum": "disarida"}
        kisiler[k["anahtar"]] = k
    kalk(k)
    for a in kisiler.values():            # aynı tarayıcının bıraktığı eski masada kimse boşuna beklemesin
        if a is not k and a["kod"] == k["kod"] and a["durum"] == "bekliyor" and terk_mi(a):
            kalk(a)
    k["engelli"] |= engeller
    k.update(ag=ag, okul=okul, okul_key=sade(okul), ders=ders, ders_key=sade(ders),
             hedef=hedef, dakika=veri["dakika"], tarz=veri["tarz"], baska=veri.get("baska") is True,
             rumuz=rumuz_uret(), yer=secrets.token_hex(3), durum="bekliyor", bekleme=time.time(), gorulme=time.time())
    kisi_adimi(k, "oturan")
    if k["kod"] in haberler:              # bildirim isteği son oturulan okulu izlesin
        haberler[k["kod"]].update(okul_key=k["okul_key"], baska=k["baska"], engelli=k["engelli"])
    eslestir(k)
    return dict(gorunum(k), anahtar=k["anahtar"])


def masa_al(k, *evreler):
    m = k["masa"]
    if not m:
        raise Hata("Şu anda bir masada değilsin.")
    ilerlet(m)
    if m["evre"] not in evreler:
        raise Hata("Bu artık yapılamıyor, masanın durumu değişti.")
    return m


def sinyal(veri, k):
    m = masa_al(k, "calisma")
    if secim(veri, "ad", SINYALLER) is None:
        raise Hata("Bilinmeyen işaret.")
    m["sinyaller"][k["id"]] = {"ad": veri["ad"], "an": time.time()}


def oy(veri, k):
    ad = secim(veri, "ad", OYLAR)
    if ad is None:
        raise Hata("Bilinmeyen seçim.")
    m = masa_al(k, *(("calisma",) if ad == "mola" else ("mola",)))
    if ad == "tanis" and m["baska_okul"]:
        raise Hata("Farklı okullardasınız, buluşma bu masada kapalı.")
    kume = m["oylar"][ad]
    kume.symmetric_difference_update({k["id"]}) if len(kume) < 2 else None
    if ad == "tanis" and k["id"] not in kume:
        m["ipuclari"].pop(k["id"], None)      # istek geri alındı
    if len(kume) == 2:
        if ad == "mola":
            molaya_gec(m)
        elif ad == "tur":
            calismaya_gec(m)


def mesaj(veri, k):
    m = masa_al(k, "mola")
    if not m["sohbet"]:
        raise Hata("Bu masa sessiz, sohbet kapalı.")
    cikartma = secim(veri, "cikartma", CIKARTMALAR)
    if veri.get("cikartma") is not None and cikartma is None:
        raise Hata("Bilinmeyen çıkartma.")
    metin = "" if cikartma else uygun(temiz(veri, "metin", 300))
    # Numarayı parça parça göndermeyi de yakala: "0532", "123", "4567"
    parcalar = [duz(metin)]
    yalniz_sayi = re.compile(r"[\d\s.()/+*-]+").fullmatch
    for x in reversed([duz(x["metin"]) for x in m["mesajlar"] if x["kim"] == k["id"] and not x["cikartma"]]):
        if not (yalniz_sayi(parcalar[-1]) and yalniz_sayi(x)):
            break
        parcalar.insert(0, x)
    if len(parcalar) > 1:
        iletisimsiz(" ".join(parcalar))
    if (metin or cikartma) and time.time() - k.get("son_mesaj", 0) < MESAJ_ARASI:
        raise Hata("Çok hızlı yazıyorsun.")
    if metin or cikartma:
        k["son_mesaj"] = time.time()
        m["mesajlar"] = (m["mesajlar"] + [{"kim": k["id"], "metin": metin, "cikartma": cikartma, "an": time.time()}])[-100:]


def ipucu(veri, k):
    """Kişinin kendini tarif ettiği ipucu; karşı taraf ancak o da tanışmak isterse görür."""
    m = masa_al(k, "mola")
    if k["id"] not in m["oylar"]["tanis"]:
        raise Hata("Önce tanışmak istediğini belirt.")
    metin = temiz(veri, "metin", 120)
    if not metin:
        raise Hata("İpucunu yaz ya da önerilerden birini seç.")
    m["ipuclari"][k["id"]] = uygun(metin, siki=True)


def sikayet_yaz(k, neden, aciklama):
    """Şikâyeti sunucu kaydına tek satır yazar; bunu yalnızca Render hesabının sahibi görür.

    Şikâyet edenin kim olduğu ve kendi mesajları yazılmaz.
    """
    m, e = k["masa"], es(k)
    kayit = {"an": time.strftime("%Y-%m-%d %H:%M", time.gmtime(time.time() + 3 * 3600)), "neden": neden,
             "aciklama": aciklama, "kod": e["kod"], **m["yazilan"][e["id"]],
             # İpucunu yalnızca şikâyet eden de görebildiyse ekle
             "ipucu": m["ipuclari"].get(e["id"]) if len(m["oylar"]["tanis"]) == 2 else None,
             "mesajlar": [x["cikartma"] or x["metin"] for x in m["mesajlar"] if x["kim"] == e["id"]
                          and time.time() - x["an"] < SILME_SURESI]}
    deneme = deneme_mi(sade(kayit["okul"]))
    print("DENEME-SIKAYETI" if deneme else "SIKAYET", json.dumps(kayit, ensure_ascii=False), flush=True)
    haber_ver(deneme)


haber_bekleyen = {}   # deneme mi -> henüz bildirilmemiş şikâyet sayısı; anahtar varsa gönderen iş parçacığı çalışıyor


def haber_ver(deneme):
    """Yöneticinin telefonuna şikâyet geldiğini bildirir. İsteği bekletmez, hata verse de şikâyet kayıttadır."""
    if not BILDIRIM_ADRESI.startswith("https://"):
        return
    with kilit:
        calisiyor = deneme in haber_bekleyen
        haber_bekleyen[deneme] = haber_bekleyen.get(deneme, 0) + 1
    if not calisiyor:
        threading.Thread(target=haber_dongusu, args=(deneme,), daemon=True).start()


def haber_dongusu(deneme):
    while True:
        with kilit:
            sayi = haber_bekleyen[deneme]
            if not sayi:
                del haber_bekleyen[deneme]
                return
            haber_bekleyen[deneme] = 0
        if not haber_gonder(sayi, deneme):
            with kilit:
                haber_bekleyen[deneme] += sayi   # sonraki turda yeniden dene
        time.sleep(BILDIRIM_ARASI)


def haber_gonder(sayi, deneme):
    """Dışarıya yalnızca sayı gider: okul, mesaj, kod ya da sitenin adı gönderilmez."""
    baslik = "Deneme şikâyeti" if deneme else "Yeni şikâyet"
    metin = f"{sayi} {'deneme şikâyeti' if deneme else 'yeni şikâyet'} var. Render kayıtlarında {'DENEME-SIKAYETI' if deneme else 'SIKAYET'} diye ara."
    for bekle in (0, 15, 60):
        time.sleep(bekle)
        try:
            istek = urllib.request.Request(BILDIRIM_ADRESI, metin.encode(), {
                "Title": f"=?UTF-8?B?{base64.b64encode(baslik.encode()).decode()}?=", "Priority": "default" if deneme else "high"})
            with urllib.request.urlopen(istek, timeout=10):
                return True
        except Exception as h:
            hata = f"{type(h).__name__} {getattr(h, 'code', '')}".strip()
    print("BILDIRIM-GONDERILEMEDI", hata, flush=True)   # adres gizlidir, yazılmaz
    return False


def ayril(veri, k):
    ek = None
    if k["masa"] and veri.get("bildir") is True:
        if veri.get("neden") is not None:
            neden = secim(veri, "neden", SIKAYET_NEDENLERI)
            if neden is None:
                raise Hata("Şikâyet nedenini seç.")
            sikayet_yaz(k, neden, temiz(veri, "aciklama", 200))
        e = es(k)
        k["engelli"].add(e["kod"])
        k["engelli_iz"][e["iz"]] = time.time()
        k["masa"]["bildirildi"] = True
        ek = {"engel": e["kod"]}          # engelleyenin cihazı saklar, sonraki oturuşlarda geri gönderir
    kalk(k)
    return ek


def baska_ac(veri, k):
    """Beklerken başka okullara da açılır; bekleme süresi korunur, sırası kaybolmaz."""
    if k["durum"] == "bekliyor" and not k["baska"]:
        k["baska"] = True
        if k["kod"] in haberler:
            haberler[k["kod"]]["baska"] = True
        if "haber" in k:                  # başka okullardan haber bekleyenler de öğrensin
            k["haber"] += haber_sal(k)


# ---- biri gelince haber ver ----
haberler = {}                   # cihaz kodu -> bildirim adresi ve kimler gelince haber verileceği
haber_kuyrugu = queue.SimpleQueue()


def haber(veri, k):
    """Bekleyen kişi giderse, uygun biri oturunca cihazına bir kez bildirim gelir."""
    if veri.get("iptal") is True:
        haberler.pop(k["kod"], None)
    elif veri.get("adres") is None:
        return {"bildirim_anahtari": webpush.ACIK}
    elif k["durum"] != "bekliyor":
        raise Hata("Bildirim istemek için önce masaya otur.")
    elif not webpush.adres_gecerli(veri["adres"]):
        raise Hata("Bu tarayıcıya bildirim gönderilemiyor.")
    elif len(haberler) >= EN_COK_HABER and k["kod"] not in haberler:
        raise Hata("Şu an çok fazla bildirim isteği var. Daha sonra yeniden dene.")
    else:
        haberler[k["kod"]] = {"adres": veri["adres"], "okul_key": k["okul_key"], "baska": k["baska"],
                              "engelli": k["engelli"], "an": time.time()}
        kisi_adimi(k, "haber_isteyen")


def haber_yolla(kod):
    """Bildirimi sıraya koyar ve isteği siler: bir kez gönderilir."""
    h = haberler.pop(kod, None)
    if h:
        haber_kuyrugu.put(h["adres"])
        if not deneme_mi(h["okul_key"]):
            adim_say("haber_giden")


def haber_sal(k):
    """k bekliyor: haber isteyenlerden onunla eşleşebilecek olanlara bildirim gönderir, sayısını döndürür."""
    if time.gmtime(time.time() + 3 * 3600).tm_hour in HABER_GECE:
        return 0
    masada = {x["kod"] for x in kisiler.values() if x["durum"] == "bekliyor" and aktif_mi(x)
              or x["masa"] and x["masa"]["evre"] in ("calisma", "mola")}
    sayi = 0
    for kod, h in list(haberler.items()):
        if (kod not in masada and deneme_mi(h["okul_key"]) == deneme_mi(k["okul_key"])
                and (h["okul_key"] == k["okul_key"] or h["baska"] and k["baska"])
                and kod not in k["engelli"] and k["kod"] not in h["engelli"]):
            haber_yolla(kod)
            sayi += 1
    return sayi


def haber_gonderici():
    while True:
        adres = haber_kuyrugu.get()
        try:
            kod = webpush.gonder(adres, SILME_SURESI)
            hata = None if kod in (200, 201, 202, 204, 404, 410) else kod     # 404 ve 410: kişi izni kapatmış
        except Exception as h:
            hata = type(h).__name__
        if hata:
            print("HABER-GONDERILEMEDI", hata, flush=True)      # adres yazılmaz


def takvim():
    """Masa saatini 30 akşam hatırlatan takvim dosyası. Türkiye yıl boyunca UTC+3 olduğu için saat UTC yazılır."""
    simdi = time.time()
    tr = time.gmtime(simdi + 3 * 3600)
    gun = time.strftime("%Y%m%d", time.gmtime(simdi + 3 * 3600 + (86400 if tr.tm_hour >= MASA_SAATI else 0)))
    return "\r\n".join([
        "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Karsi Sandalye//TR", "BEGIN:VEVENT",
        "UID:masa-saati@karsi-sandalye.onrender.com", "DTSTAMP:" + time.strftime("%Y%m%dT%H%M%SZ", time.gmtime(simdi)),
        f"DTSTART:{gun}T{MASA_SAATI - 3:02}0000Z", "DURATION:PT30M", "RRULE:FREQ=DAILY;COUNT=30",
        "SUMMARY:Karşı Sandalye: masaya otur", "DESCRIPTION:Masaya otur: " + webpush.SITE, "URL:" + webpush.SITE,
        "BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:Masaya oturma saati yaklaşıyor", "TRIGGER:-PT10M", "END:VALARM",
        "END:VEVENT", "END:VCALENDAR", ""]).encode()


salon_bellegi = {}              # deneme mi -> an, ilk yerler, bütün yerlerin adları


def karakter(k):
    """Rumuzun çizimi: yerin rastgele adı, sıfatın ve hayvanın sırası."""
    sifat, hayvan = k["rumuz"].split(" ", 1)
    return [k["yer"], SIFATLAR.index(sifat), HAYVANLAR.index(hayvan)]


def salon(k, bilinen):
    """Ortak salon: o an bekleyen ya da eşleşmiş çalışan herkesin yalnızca karakteri.

    Okul, ders, hedef ve yazılan hiçbir şey gitmez; yerin adı her oturuşta yeniden üretilir.
    """
    deneme = deneme_mi(k["okul_key"])
    an, ilk, adlar = salon_bellegi.get(deneme, (0, None, None))
    if not 0 <= time.time() - an < 1:       # herkes için saniyede bir kez sayılır
        hepsi = [x for x in kisiler.values() if deneme_mi(x.get("okul_key", "")) == deneme
                 and (x["durum"] == "bekliyor" and aktif_mi(x)
                      or x["durum"] == "masada" and x["masa"]["evre"] in ("calisma", "mola"))]
        ilk, adlar = [karakter(x) for x in hepsi[:SALON_YERI]], {x["yer"] for x in hepsi}
        salon_bellegi[deneme] = time.time(), ilk, adlar
    yerler = [y for y in ilk if y[0] != k["yer"]][:SALON_YERI - 1]
    kisi = len(adlar) + (k["yer"] not in adlar)
    iz = hashlib.blake2b(json.dumps([kisi, yerler]).encode(), digest_size=4).hexdigest()
    return {"yerim": karakter(k)} | ({} if iz == bilinen else {"salon": {"iz": iz, "kisi": kisi, "yerler": yerler}})


def gorunum(k):
    m = k["masa"]
    if k["durum"] == "bekliyor":
        eslestir(k)
        m = k["masa"]
    g = {"durum": k["durum"], "rumuz": k.get("rumuz"), "okul": k.get("okul"),
         "ders": k.get("ders"), "hedef": k.get("hedef"),
         "sure": k.get("dakika"), "tarz": k.get("tarz"), "baska": k.get("baska", False)}
    if k["durum"] == "bekliyor":
        g["bekledi"] = int(time.time() - k["bekleme"])
        if g["bekledi"] >= 60:
            kisi_adimi(k, "bekleyen")
        if g["bekledi"] >= HABER_BEKLE and "haber" not in k:
            k["haber"] = haber_sal(k)
        g.update(haber=k.get("haber", 0), haberim=k["kod"] in haberler)
        g["okulda"] = sum(1 for x in kisiler.values() if x is not k and x["durum"] == "masada"
                          and x["okul_key"] == k["okul_key"] and x["masa"]["evre"] in ("calisma", "mola"))
    if m:
        ilerlet(m)
        e = es(k)
        acik = m["evre"] in ("calisma", "mola")   # kapandıysa karşı taraf başka masada olabilir
        s = m["sinyaller"]
        o = m["oylar"]
        tanis = len(o["tanis"]) == 2 and not m["bildirildi"]
        g.update(baska_okul=m["baska_okul"], evre=m["evre"], kalan=max(0, m["bitis"] - time.time()), hiz=hiz, dakika=m["dakika"],
                 tur=m["tur"], sohbet=m["sohbet"], ortak_ders=acik and k["ders_key"] == e["ders_key"],
                 es={"rumuz": e["rumuz"], "okul": e["okul"] if m["baska_okul"] else None, "ders": e["ders"], "hedef": e["hedef"],
                     "ekranda": aktif_mi(e), "sinyal": s.get(e["id"], {}).get("ad")} if acik else None,
                 benim_sinyal=s.get(k["id"], {}).get("ad"),
                 mesajlar=[{"ben": x["kim"] == k["id"], "metin": x["metin"], "cikartma": x["cikartma"]} for x in m["mesajlar"]] if acik else [],
                 oy={"mola": k["id"] in o["mola"], "es_mola": e["id"] in o["mola"],
                     "tur": k["id"] in o["tur"], "es_tur": e["id"] in o["tur"],
                     # Karşı tarafın tanışma isteği yalnızca karşılıklıysa görünür
                     "tanis": k["id"] in o["tanis"]},
                 tanisma=tanis, ipucum=m["ipuclari"].get(k["id"]),
                 es_ipucu=m["ipuclari"].get(e["id"]) if tanis else None)
    return g


EYLEMLER = {"/api/sinyal": sinyal, "/api/oy": oy, "/api/mesaj": mesaj, "/api/ipucu": ipucu, "/api/ayril": ayril, "/api/baska": baska_ac, "/api/haber": haber,
            "/api/durum": lambda veri, k: None}


EK_DOSYALAR = {f"/{y.parent.name}/{y.name}": y for k in ("yazi", "simge") for y in Path(__file__).with_name(k).iterdir()
               if y.suffix in (".woff2", ".css", ".png", ".webmanifest")}
YAYINDA = "RENDER" in os.environ       # yalnızca orada vekil sunucunun başlıklarına güvenilir


@lru_cache(4)
def sayfa_surumu(_degisme):
    return hashlib.sha256(SAYFA.read_bytes().replace(b"\r\n", b"\n")).hexdigest()[:12]


def surum():
    """Sayfanın içeriğinden çıkan kısa kod; açık sekmeler yeni sürümü bununla anlar."""
    return sayfa_surumu(SAYFA.stat().st_mtime)


@lru_cache(64)
def oku(dosya, _degisme):
    """Dosyanın içeriği, sıkıştırılmışı ve başlıkları."""
    ham = dosya.read_bytes()
    csp, onbellek = "default-src 'none'; frame-ancestors 'none'", "public, max-age=604800"
    if dosya in (GIZLILIK, COCUK):
        for ad, bos in (("VERI_SORUMLUSU", "Karşı Sandalye ekibi"), ("ILETISIM_EPOSTA", "Henüz eklenmedi")):
            ham = ham.replace(f"{{{{{ad}}}}}".encode(), html.escape(os.environ.get(ad) or bos).encode())
        csp = "default-src 'none'; style-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
        onbellek = "public, max-age=3600"
    elif dosya == SAYFA:
        # Yalnızca sayfanın kendi kodu çalışsın: içeriğinin özeti tarayıcıya bildirilir
        ham = ham.replace(b"\r\n", b"\n").replace(b'name="surum" content=""', f'name="surum" content="{surum()}"'.encode(), 1)
        ozet = {e: "'sha256-" + base64.b64encode(hashlib.sha256(
            ham.split(f"<{e}>".encode(), 1)[1].split(f"</{e}>".encode(), 1)[0]).digest()).decode() + "'"
            for e in ("script", "style")}
        csp = (f"default-src 'none'; script-src {ozet['script']}; style-src 'self' {ozet['style']}; font-src 'self'; "
               "img-src 'self' data:; manifest-src 'self'; worker-src 'self'; require-trusted-types-for 'script'; trusted-types bildirim; connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'")
        onbellek = "no-store"
    elif dosya == OKUL_DOSYASI:
        onbellek = "public, max-age=86400"
    elif dosya == BILDIRIM_KODU:
        csp, onbellek = "default-src 'none'; img-src 'self'", "no-cache"
    tur = {".html": "text/html; charset=utf-8", ".json": "application/json; charset=utf-8",
           ".css": "text/css; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".woff2": "font/woff2", ".png": "image/png",
           ".webmanifest": "application/manifest+json; charset=utf-8"}[dosya.suffix]
    return ham, None if dosya.suffix in (".woff2", ".png") else gzip.compress(ham), tur, csp, onbellek


class Sunucu(ThreadingHTTPServer):
    request_queue_size = 128
    yer = threading.BoundedSemaphore(EN_COK_BAGLANTI)

    def process_request(self, istek, adres):
        if not self.yer.acquire(blocking=False):
            return self.shutdown_request(istek)
        try:
            super().process_request(istek, adres)
        except BaseException:
            self.yer.release()
            raise

    def process_request_thread(self, istek, adres):
        acik_baglantilar[istek] = time.time()
        try:
            super().process_request_thread(istek, adres)
        finally:
            acik_baglantilar.pop(istek, None)
            self.yer.release()

    def handle_error(self, istek, adres):
        print("istek hatasi:", type(sys.exception()).__name__, flush=True)   # IP ve içerik yazılmaz


class Isleyici(BaseHTTPRequestHandler):
    timeout = 10                # yarım bırakılan bağlantılar sunucuyu tutmasın

    def version_string(self):
        return "ks"             # kullanılan yazılımı ve sürümünü söyleme

    def yanit(self, kod, govde, tur="application/json; charset=utf-8", csp="default-src 'none'; frame-ancestors 'none'",
              onbellek="no-store", sikisik=None):
        if sikisik and "gzip" in self.headers.get("Accept-Encoding", ""):
            govde = sikisik
        else:
            sikisik = None
        self.close_connection = True
        with kilit:
            # Sınırı aşan adrese ve kota bitince tek bayt bile gönderme
            if self.command not in ("GET", "HEAD") and not izin(
                    api_kovalari, self.ziyaretci(), API_HIZI, API_HIZI * SILME_SURESI, len(govde) + YANIT_EKI):
                return
            if self.internetten() and not kota_izni(len(govde)):
                return
        self.send_response(kod)
        basliklar = {"Content-Type": tur, "Content-Length": str(len(govde)), "Cache-Control": onbellek,
                     "Content-Security-Policy": csp, "X-Content-Type-Options": "nosniff", "X-Surum": surum(),
                     "Cross-Origin-Resource-Policy": "same-origin"}
        if YAYINDA:
            basliklar["Strict-Transport-Security"] = "max-age=31536000"
        if sikisik:
            basliklar["Content-Encoding"] = "gzip"
        if tur.startswith("text/html"):
            basliklar |= {
                "X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer",
                "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=(), screen-wake-lock=(self)",
                "Cross-Origin-Opener-Policy": "same-origin"}
        for ad, deger in basliklar.items():
            self.send_header(ad, deger)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(govde)

    def js(self, kod, nesne):
        self.yanit(kod, json.dumps(nesne, ensure_ascii=False).encode("utf-8", "replace"))

    def send_error(self, kod, *a, **b):
        """Tanınmayan yöntem ya da bozuk istek: hazır hata sayfası yerine aynı sınırlara bağlı kısa yanıt."""
        self.close_connection = True
        if getattr(self, "headers", None) is not None:
            self.js(405 if kod == 501 else kod, {"hata": "Bu istek kabul edilmiyor."})

    def internetten(self):
        """Render'ın kendi sağlık kontrolü Cloudflare'den geçmez, veri kotasından düşmez."""
        return not YAYINDA or "CF-Connecting-IP" in self.headers

    def ozet(self, metin):
        return hashlib.blake2b(metin.encode("utf-8", "replace"), key=TUZ, digest_size=12).digest()

    def ziyaretci(self):
        ip = self.client_address[0]
        if YAYINDA:
            ip = self.headers.get("CF-Connecting-IP") or ip
        try:
            adres = ipaddress.ip_address(ip)
            if adres.version == 6:          # bir ev ya da telefon /64'ün tamamını kullanabilir: tek ziyaretçi say
                ip = str(adres.ipv4_mapped or ipaddress.ip_network((int(adres) >> 64 << 64, 64)))
        except ValueError:
            pass
        return self.ozet(ip)

    def do_GET(self):
        self.close_connection = True
        yol = self.path.split("?")[0]
        dosya = {"/": SAYFA, "/universiteler.json": OKUL_DOSYASI, "/gizlilik": GIZLILIK, "/sw.js": BILDIRIM_KODU, "/cocuk-guvenligi": COCUK}.get(yol) or EK_DOSYALAR.get(yol)
        ham, sikisik, tur, csp, onbellek = oku(dosya, dosya.stat().st_mtime) if dosya else (b"", b"", "", "", "")
        if yol == "/masa-saati.ics":
            ham = takvim()
        # Aynı kütüphaneden gelen onlarca kişiye yeter, sürekli indirene yetmez
        with kilit:
            if not izin(dosya_kovalari, self.ziyaretci(), DOSYA_HIZI, DOSYA_HIZI * SILME_SURESI, len(sikisik or ham) + YANIT_EKI):
                return
        if yol == "/surum":
            self.js(200, {})                # sürüm başlıkta
        elif yol == "/masa-saati.ics":
            self.yanit(200, ham, "text/calendar; charset=utf-8")
        elif dosya:
            self.yanit(200, ham, tur, csp, onbellek, sikisik)
        else:
            self.js(404, {"hata": "Sayfa yok."})

    do_HEAD = do_GET

    def do_POST(self):
        self.close_connection = True
        # Başka sitelerin, ziyaretçinin tarayıcısı üzerinden istek göndermesini engelle
        if (self.headers.get_content_type() != "application/json"
                or self.headers.get("Sec-Fetch-Site", "same-origin") != "same-origin"):
            return self.js(403, {"hata": "Bu istek kabul edilmiyor."})
        try:
            uzunluk = int(self.headers.get("Content-Length", 0))
            if not 0 < uzunluk <= 4096:
                raise ValueError
            veri = json.loads(self.rfile.read(uzunluk))
            if not isinstance(veri, dict):
                raise ValueError
        except (ValueError, RecursionError):
            return self.js(400, {"hata": "İstek okunamadı."})
        try:
            with kilit:
                kod, sonuc = self.isle(veri)
        except Hata as h:
            kod, sonuc = 422, {"hata": str(h)}
        except Exception as h:
            print("sunucu hatasi:", type(h).__name__, flush=True)
            kod, sonuc = 500, {"hata": "Bir sorun oluştu. Yeniden dene."}
        self.js(kod, sonuc)         # kilit bırakıldıktan sonra: yavaş bağlantı kimseyi bekletmez

    def isle(self, veri):
        cok_hizli = 429, {"hata": "Çok fazla istek geldi. Biraz bekleyip yeniden dene."}
        ip = self.ziyaretci()
        if not izin(kovalar, ("genel", ip), 200, 400):
            return cok_hizli
        if self.path == "/api/adim":
            ad = secim(veri, "ad", SAYFA_ADIMLARI)
            if ad and izin(kovalar, ("adim", ip), .5, 60):
                adim_say(ad)
            return 200, {}
        anahtar = veri.get("anahtar")
        k = kisiler.get(anahtar) if isinstance(anahtar, str) else None
        if self.path != "/api/otur" and self.path not in EYLEMLER:
            return 404, {"hata": "Böyle bir işlem yok."}
        if k:
            if not izin(kisi_kovalari, k["id"], 1.5, 25):
                return cok_hizli
            k["gorulme"] = time.time()
        elif self.path != "/api/otur":
            # Anahtar tahmin etmeyi yavaşlat
            return (401, {"hata": "Masan kapandı ve bilgilerin silindi. Yeniden oturabilirsin."}) \
                if izin(kovalar, ("tahmin", ip), 5, 60) else cok_hizli
        # Uygulama ve eski sayfa salonu istemez, onlara gönderilmez
        salonlu = lambda g, k: g | (salon(k, veri["salon"]) if g["durum"] == "bekliyor" and isinstance(veri.get("salon"), str) else {})
        if self.path == "/api/otur":
            # Yeni kayıt adres başına, masa değiştirme kişi başına sınırlı
            if not (izin(kisi_kovalari, ("otur", k["id"]), 1 / 15, 6) if k else izin(yeni_kovalari, ip, .5, 300)):
                return cok_hizli
            g = otur(veri, k, self.ozet(ip.hex() + self.headers.get("User-Agent", "")), self.ozet(ip.hex()))
            return 200, salonlu(g, kisiler[g["anahtar"]])
        # Tek adres bildirim listesini doldurup başkalarının yerini kapmasın
        if self.path == "/api/haber" and veri.get("adres") is not None and not izin(haber_kovalari, ip, 1 / 20, 30):
            return cok_hizli
        ek = EYLEMLER[self.path](veri, k)
        return 200, salonlu(gorunum(k), k) | (ek or {})

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8000)))
    p.add_argument("--ag", action="store_true", help="aynı ağdaki cihazlara aç")
    p.add_argument("--hiz", type=float, default=1.0, help="deneme için zamanı hızlandır")
    a = p.parse_args()
    hiz = max(1.0, a.hiz)
    threading.Thread(target=surekli_supur, daemon=True).start()
    threading.Thread(target=haber_gonderici, daemon=True).start()
    sunucu = Sunucu(("0.0.0.0" if a.ag or "PORT" in os.environ else "127.0.0.1", a.port), Isleyici)
    if not os.environ.get("ILETISIM_EPOSTA"):
        print("UYARI: ILETISIM_EPOSTA ayarlanmamis, gizlilik sayfasinda iletisim adresi yok", flush=True)
    if not BILDIRIM_ADRESI.startswith("https://"):
        print("UYARI: BILDIRIM_ADRESI yok ya da https:// ile baslamiyor, sikayet gelince kimseye haber gitmez", flush=True)
    print(f"Hazir: http://localhost:{a.port}", flush=True)
    try:
        sunucu.serve_forever()
    except KeyboardInterrupt:
        pass
