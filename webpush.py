"""Tarayıcı bildirimi (Web Push) göndermek için gereken en küçük parça.

Bildirimin içi boştur: aradaki servis (Google, Apple, Mozilla, Microsoft) yalnızca "haber var" bilgisini taşır,
ekranda çıkan yazı sw.js içinde durur. İçerik olmadığı için şifreleme gerekmez, yalnızca gönderen imzalanır (VAPID).

İmza anahtarı her açılışta yeniden üretilir ve hiçbir yere yazılmaz. Bildirim istekleri de yalnızca bellekte
durduğu için ikisi birlikte kaybolur; bu anahtarla bu sitenin boş bildiriminden başka bir şey imzalanmaz.
"""
import base64
import hashlib
import http.client
import json
import secrets
import time
from urllib.parse import urlsplit

# P-256 eğrisi (FIPS 186-4)
P = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff
N = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551
G = (0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296,
     0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5)

# İstek yalnızca bilinen bildirim servislerine gider; yoksa adres yazan biri sunucuya istediği yere istek attırabilirdi
SERVISLER = ("fcm.googleapis.com", "updates.push.services.mozilla.com")
SERVIS_SONLARI = (".push.apple.com", ".notify.windows.com")
SITE = "https://karsi-sandalye.onrender.com"
JETON_OMRU = 12 * 3600


def b64(ham):
    return base64.urlsafe_b64encode(ham).rstrip(b"=").decode()


def topla(a, b):
    if a is None or b is None:
        return a or b
    if a[0] == b[0]:
        if (a[1] + b[1]) % P == 0:
            return None
        egim = (3 * a[0] * a[0] - 3) * pow(2 * a[1], -1, P)
    else:
        egim = (b[1] - a[1]) * pow(b[0] - a[0], -1, P)
    x = (egim * egim - a[0] - b[0]) % P
    return x, (egim * (a[0] - x) - a[1]) % P


def carp(k, nokta):
    sonuc = None
    while k:
        if k & 1:
            sonuc = topla(sonuc, nokta)
        nokta = topla(nokta, nokta)
        k >>= 1
    return sonuc


def imzala(metin, gizli, k=None):
    """ES256: r ve s, 32'şer bayt."""
    e = int.from_bytes(hashlib.sha256(metin).digest())
    while True:
        tek = k or secrets.randbelow(N - 1) + 1
        r = carp(tek, G)[0] % N
        s = pow(tek, -1, N) * (e + r * gizli) % N
        if r and s:
            return r.to_bytes(32) + s.to_bytes(32)


GIZLI = secrets.randbelow(N - 1) + 1
ACIK = b64(b"\x04" + b"".join(x.to_bytes(32) for x in carp(GIZLI, G)))
jetonlar = {}      # servis -> (jeton, üretildiği an)


def jeton(servis):
    j, an = jetonlar.get(servis, ("", 0))
    if time.time() - an > JETON_OMRU / 2:
        an = time.time()
        govde = ".".join(b64(json.dumps(x, separators=(",", ":")).encode()) for x in (
            {"typ": "JWT", "alg": "ES256"}, {"aud": f"https://{servis}", "exp": int(an) + JETON_OMRU, "sub": SITE}))
        j = govde + "." + b64(imzala(govde.encode(), GIZLI))
        if len(jetonlar) > 50:            # uydurma alt adreslerle büyümesin
            jetonlar.clear()
        jetonlar[servis] = j, an
    return j


def adres_gecerli(adres):
    if not isinstance(adres, str) or not 20 < len(adres) <= 1024 or not adres.isascii() or not adres.isprintable() or " " in adres:
        return False
    try:
        a = urlsplit(adres)
        return (a.scheme == "https" and a.netloc == a.hostname and len(a.path) > 1 and not a.fragment
                and (a.hostname in SERVISLER or a.hostname.endswith(SERVIS_SONLARI)))
    except ValueError:
        return False


def gonder(adres, omur):
    """Boş bildirimi gönderir, servisin yanıt kodunu döndürür. Yönlendirme izlenmez."""
    a = urlsplit(adres)
    b = http.client.HTTPSConnection(a.hostname, timeout=10)
    try:
        b.request("POST", a.path + (f"?{a.query}" if a.query else ""), b"", {
            "TTL": str(omur), "Urgency": "high", "Content-Length": "0",
            "Authorization": f"vapid t={jeton(a.hostname)}, k={ACIK}"})
        return b.getresponse().status
    finally:
        b.close()
