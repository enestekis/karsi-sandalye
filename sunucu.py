"""Karşı Sandalye - anonim kütüphane çalışma arkadaşı.

Çalıştır:  python sunucu.py          (yalnızca bu bilgisayar)
           python sunucu.py --ag     (aynı Wi-Fi'daki telefonlar da girebilir)
           python sunucu.py --hiz 60 (deneme: 25 dakika 25 saniyede geçer)

Her şey bellekte durur; sunucu kapanınca silinir.
"""
import argparse
import json
import os
import random
import re
import secrets
import threading
import time
import unicodedata
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

SAYFA = Path(__file__).with_name("index.html")
OKUL_DOSYASI = Path(__file__).with_name("universiteler.json")
SURELER = (25, 50, 90)
MOLA_DK = 10
BEKLEYEN_ZAMAN_ASIMI = 90   # arka plandaki sekmeler dakikada bir sorabiliyor
UNUTMA_SURESI = 3 * 3600
BOSTA_UNUTMA = 600         # masadan kalkmış ve 10 dakikadır görünmeyen silinir
BEKLEYEN_UNUTMA = 3600     # telefonu kilitlenen, dönünce beklemeye devam edebilsin
EN_COK_KISI = 5000
MESAJ_ARASI = 0.7           # saniye
SINYALLER = {"devam", "zor", "az", "bitti"}
OYLAR = {"mola", "tur", "tanis"}

SIFATLAR = ["Uykusuz", "Sakin", "Dalgın", "İnatçı", "Meraklı", "Kahveli", "Sessiz",
            "Azimli", "Gözlüklü", "Telaşsız", "Düşünceli", "Gececi"]
HAYVANLAR = ["Baykuş", "Kirpi", "Tilki", "Kaplumbağa", "Karga", "Sincap", "Vaşak",
             "Leylek", "Su Samuru", "Porsuk", "Kedi", "Martı"]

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
    return " ".join(deger.split())[:sinir] if isinstance(deger, str) else ""


class Hata(Exception):
    pass


SAYI_SOZLERI = set("sifir bir iki uc dort bes alti yedi sekiz dokuz on yirmi otuz kirk elli "
                   "altmis yetmis seksen doksan yuz".split())
PLATFORM = re.compile(r"\b(instagram\w*|insta(m|n|dan|da|ya|yi|si)?|ig|snapchat\w*|snap(im|ten|chatim)?|telegram\w*|"
                      r"whatsapp\w*|whatsap\w*|wp|discord\w*|tiktok\w*|facebook\w*|twitter\w*|linkedin\w*|"
                      r"gmail|hotmail|numaram|nickim|kullanici ad\w*)\b")
ADRES = re.compile(r"@\s*\w|https?:|www\.|\b(t|wa)\.me\b|\w\.(com|net|org|gg|edu|tr)\b", re.I)
HESAP = re.compile(r"\w_|_\w|[^\W\d_]{2,}\d{2,}|[^\W\d_]{2,}\.[^\W\d_]{2,}")


def iletisim_var(metin, siki=False):
    """Telefon numarası, sosyal medya ya da adres içeriyor mu?

    siki: kullanıcı adına benzeyen sözcükleri de (ali_34, ali.veli) yakalar.
    """
    metin = "".join(c for c in unicodedata.normalize("NFKC", metin) if unicodedata.category(c) != "Cf")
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
            m["evre"] = "bitti"


def molaya_gec(m):
    m.update(evre="mola", bitis=time.time() + MOLA_DK * 60 / hiz, tur=m["tur"] + 1)
    m["oylar"]["mola"].clear()


def calismaya_gec(m):
    m.update(evre="calisma", bitis=time.time() + m["dakika"] * 60 / hiz, sinyaller={})
    m["oylar"]["tur"].clear()


def eslestir(k):
    adaylar = [a for a in kisiler.values()
               if a is not k and a["durum"] == "bekliyor" and aktif_mi(a)
               and a["okul_key"] == k["okul_key"]
               and a["id"] not in k["engelli"] and k["id"] not in a["engelli"]]
    if not adaylar:
        return
    # Önce aynı ders, sonra aynı tarz, sonra yakın süre, sonra en uzun bekleyen
    a = min(adaylar, key=lambda a: (a["ders_key"] != k["ders_key"], a["tarz"] != k["tarz"],
                                    abs(a["dakika"] - k["dakika"]), a["bekleme"]))
    if a["rumuz"] == k["rumuz"]:
        k["rumuz"] = rumuz_uret(a["rumuz"])
    m = {"kisiler": [a, k], "dakika": min(a["dakika"], k["dakika"]), "tur": 0,
         "sohbet": a["tarz"] == k["tarz"] == "sohbet", "mesajlar": [], "sinyaller": {},
         "oylar": {o: set() for o in OYLAR}, "ipuclari": {}, "bildirildi": False}
    calismaya_gec(m)
    for x in (a, k):
        x.update(durum="masada", masa=m)


def rumuz_uret(haric=None):
    while True:
        r = f"{random.choice(SIFATLAR)} {random.choice(HAYVANLAR)}"
        if r != haric:
            return r


def kalk(k):
    m = k["masa"]
    if m and m["evre"] != "ayrildi":
        m["evre"] = "ayrildi"
    k.update(durum="disarida", masa=None)


def supur():
    simdi = time.time()
    for anahtar, k in list(kisiler.items()):
        if simdi - k["gorulme"] > {"masada": UNUTMA_SURESI, "bekliyor": BEKLEYEN_UNUTMA}.get(k["durum"], BOSTA_UNUTMA):
            kalk(k)
            del kisiler[anahtar]


# ---- istekler ----

def otur(veri, k):
    okul, ders = temiz(veri, "okul", 80), temiz(veri, "ders", 40)
    okul = OKUL_ADLARI.get(sade(okul), okul)
    if len(sade(okul)) < 3:
        raise Hata("Okulunun adını yaz.")
    if not sade(ders):
        raise Hata("Hangi derse çalıştığını yaz.")
    hedef = iletisimsiz(temiz(veri, "hedef", 90))
    iletisimsiz(ders)
    if veri.get("dakika") not in SURELER or veri.get("tarz") not in ("sessiz", "sohbet"):
        raise Hata("Süre ve mola tercihini seç.")
    if veri.get("onay") is not True:
        raise Hata("Devam etmek için kütüphanede ve 18 yaşından büyük olduğunu onayla.")
    supur()
    if k is None:
        if len(kisiler) >= EN_COK_KISI:
            raise Hata("Site şu an çok kalabalık. Birkaç dakika sonra yeniden dene.")
        k = {"anahtar": secrets.token_urlsafe(24), "id": secrets.token_hex(8), "engelli": set(),
             "masa": None, "durum": "disarida"}
        kisiler[k["anahtar"]] = k
    kalk(k)
    k.update(okul=okul, okul_key=sade(okul), ders=ders, ders_key=sade(ders),
             hedef=hedef, dakika=veri["dakika"], tarz=veri["tarz"],
             rumuz=rumuz_uret(), durum="bekliyor", bekleme=time.time(), gorulme=time.time())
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
    if veri.get("ad") not in SINYALLER:
        raise Hata("Bilinmeyen işaret.")
    m["sinyaller"][k["id"]] = {"ad": veri["ad"], "an": time.time()}


def oy(veri, k):
    ad = veri.get("ad")
    if ad not in OYLAR:
        raise Hata("Bilinmeyen seçim.")
    m = masa_al(k, *(("calisma",) if ad == "mola" else ("mola",)))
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
    metin = iletisimsiz(temiz(veri, "metin", 300))
    # Numarayı parça parça göndermeyi de yakala: "0532", "123", "4567"
    parcalar = [metin]
    yalniz_sayi = re.compile(r"[\d\s.()/+*-]+").fullmatch
    for x in reversed([x["metin"] for x in m["mesajlar"] if x["kim"] == k["id"]]):
        if not (yalniz_sayi(metin) and yalniz_sayi(x)):
            break
        parcalar.insert(0, x)
    if len(parcalar) > 1:
        iletisimsiz(" ".join(parcalar))
    if metin and time.time() - k.get("son_mesaj", 0) < MESAJ_ARASI:
        raise Hata("Çok hızlı yazıyorsun.")
    if metin:
        k["son_mesaj"] = time.time()
        m["mesajlar"] = (m["mesajlar"] + [{"kim": k["id"], "metin": metin}])[-100:]


def ipucu(veri, k):
    """Kişinin kendini tarif ettiği ipucu; karşı taraf ancak o da tanışmak isterse görür."""
    m = masa_al(k, "mola")
    if k["id"] not in m["oylar"]["tanis"]:
        raise Hata("Önce tanışmak istediğini belirt.")
    metin = temiz(veri, "metin", 120)
    if not metin:
        raise Hata("İpucunu yaz ya da önerilerden birini seç.")
    m["ipuclari"][k["id"]] = iletisimsiz(metin, siki=True)


def ayril(veri, k):
    if k["masa"] and veri.get("bildir") is True:
        k["engelli"].add(es(k)["id"])
        k["masa"]["bildirildi"] = True
    kalk(k)


def gorunum(k):
    m = k["masa"]
    if k["durum"] == "bekliyor":
        eslestir(k)
        m = k["masa"]
    g = {"durum": k["durum"], "rumuz": k.get("rumuz"), "okul": k.get("okul"),
         "ders": k.get("ders"), "hedef": k.get("hedef")}
    if k["durum"] == "bekliyor":
        g["okulda"] = sum(1 for x in kisiler.values() if x is not k and x["durum"] == "masada"
                          and x["okul_key"] == k["okul_key"] and x["masa"]["evre"] in ("calisma", "mola"))
    if m:
        ilerlet(m)
        e = es(k)
        s = m["sinyaller"]
        o = m["oylar"]
        tanis = len(o["tanis"]) == 2 and not m["bildirildi"]
        g.update(evre=m["evre"], kalan=max(0, m["bitis"] - time.time()), hiz=hiz, dakika=m["dakika"],
                 tur=m["tur"], sohbet=m["sohbet"], ortak_ders=k["ders_key"] == e["ders_key"],
                 es={"rumuz": e["rumuz"], "ders": e["ders"], "hedef": e["hedef"],
                     "ekranda": aktif_mi(e), "sinyal": s.get(e["id"], {}).get("ad")},
                 benim_sinyal=s.get(k["id"], {}).get("ad"),
                 mesajlar=[{"ben": x["kim"] == k["id"], "metin": x["metin"]} for x in m["mesajlar"]],
                 oy={"mola": k["id"] in o["mola"], "es_mola": e["id"] in o["mola"],
                     "tur": k["id"] in o["tur"], "es_tur": e["id"] in o["tur"],
                     # Karşı tarafın tanışma isteği yalnızca karşılıklıysa görünür
                     "tanis": k["id"] in o["tanis"]},
                 tanisma=tanis, ipucum=m["ipuclari"].get(k["id"]),
                 es_ipucu=m["ipuclari"].get(e["id"]) if tanis else None)
    return g


EYLEMLER = {"/api/sinyal": sinyal, "/api/oy": oy, "/api/mesaj": mesaj, "/api/ipucu": ipucu, "/api/ayril": ayril,
            "/api/durum": lambda veri, k: None}


class Isleyici(BaseHTTPRequestHandler):
    timeout = 15                # yarım bırakılan bağlantılar sunucuyu tutmasın

    def yanit(self, kod, govde, tur="application/json; charset=utf-8"):
        self.send_response(kod)
        self.send_header("Content-Type", tur)
        self.send_header("Content-Length", str(len(govde)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(govde)

    def js(self, kod, nesne):
        self.yanit(kod, json.dumps(nesne, ensure_ascii=False).encode())

    def do_GET(self):
        if self.path.split("?")[0] == "/":
            self.yanit(200, SAYFA.read_bytes(), "text/html; charset=utf-8")
        elif self.path == "/universiteler.json":
            self.yanit(200, OKUL_DOSYASI.read_bytes())
        else:
            self.js(404, {"hata": "Sayfa yok."})

    do_HEAD = do_GET

    def do_POST(self):
        try:
            uzunluk = int(self.headers.get("Content-Length", 0))
            if not 0 < uzunluk <= 4096:
                raise ValueError
            veri = json.loads(self.rfile.read(uzunluk))
            if not isinstance(veri, dict):
                raise ValueError
        except ValueError:
            self.close_connection = True
            return self.js(400, {"hata": "İstek okunamadı."})
        try:
            with kilit:
                anahtar = veri.get("anahtar")
                k = kisiler.get(anahtar) if isinstance(anahtar, str) else None
                if k:
                    k["gorulme"] = time.time()
                if self.path == "/api/otur":
                    sonuc = otur(veri, k)
                elif self.path not in EYLEMLER:
                    return self.js(404, {"hata": "Böyle bir işlem yok."})
                elif k is None:
                    return self.js(401, {"hata": "Oturumun sona ermiş. Yeniden otur."})
                else:
                    EYLEMLER[self.path](veri, k)
                    sonuc = gorunum(k)
            self.js(200, sonuc)
        except Hata as h:
            self.js(422, {"hata": str(h)})

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8000)))
    p.add_argument("--ag", action="store_true", help="aynı ağdaki cihazlara aç")
    p.add_argument("--hiz", type=float, default=1.0, help="deneme için zamanı hızlandır")
    a = p.parse_args()
    hiz = max(1.0, a.hiz)
    sunucu = ThreadingHTTPServer(("0.0.0.0" if a.ag or "PORT" in os.environ else "127.0.0.1", a.port), Isleyici)
    print(f"Hazir: http://localhost:{a.port}", flush=True)
    try:
        sunucu.serve_forever()
    except KeyboardInterrupt:
        pass
