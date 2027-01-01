import contextlib
import io
import json
import unittest
from unittest import mock

import sunucu as s
from suzgec import kotu_soz_var

A, B, C = "a" * 32, "b" * 32, "c" * 32


class Temel(unittest.TestCase):
    def setUp(self):
        s.kisiler.clear()
        s.salon_bellegi.clear()
        self.an = 1e9
        y = mock.patch.object(s.time, "time", lambda: self.an)
        y.start()
        self.addCleanup(y.stop)
        self.cikti = io.StringIO()
        c = contextlib.redirect_stdout(self.cikti)
        c.__enter__()
        self.addCleanup(c.__exit__, None, None, None)

    def otur(self, cihaz, k=None, iz=None, ag=None, **ek):
        veri = dict(okul="ODTÜ", ders="Fizik", hedef="", dakika=25, tarz="sohbet", onay=True, cihaz=cihaz) | ek
        return s.kisiler[s.otur(veri, k, iz or cihaz.encode(), ag or cihaz.encode())["anahtar"]]

    def molada(self):
        a, b = self.otur(A), self.otur(B, hedef="Konu tekrarı")
        for k in (a, b):
            s.oy({"ad": "mola"}, k)
        return a, b

    def yaz(self, k, metin):
        self.an += 1
        s.mesaj({"metin": metin}, k)

    def sikayetler(self):
        return [json.loads(x.split(" ", 1)[1]) for x in self.cikti.getvalue().splitlines() if x.startswith("SIKAYET ")]


class Engel(Temel):
    def test_engel_kayitlar_silinse_de_surer(self):
        a, b = self.otur(A), self.otur(B)
        engel = s.ayril({"bildir": True}, a)["engel"]
        s.kalk(b)
        self.an += 30 * 86400
        s.supur()
        self.assertEqual(s.kisiler, {})
        a, b = self.otur(A, engeller=[engel], iz=b"x"), self.otur(B, iz=b"y")
        self.assertEqual((a["durum"], b["durum"]), ("bekliyor", "bekliyor"))
        self.assertEqual(self.otur(C)["durum"], "masada")      # başkasıyla eşleşebilir

    def test_kod_masadan_sonra_degistirilemez(self):
        a, b = self.otur(A), self.otur(B)
        s.kalk(b)
        self.otur(C, k=b)
        self.assertEqual(s.ayril({"bildir": True}, a)["engel"], s.cihaz_kodu(B))

    def test_bozuk_liste_zarar_vermez(self):
        for bozuk in ("x", 5, [1, None, {}, "zz"], {"a": 1}):
            self.assertEqual(self.otur(A, engeller=bozuk)["engelli"], set())

    def test_yasakli_cihaz_oturamaz(self):
        with mock.patch.object(s, "YASAKLI", {s.cihaz_kodu(A)}), self.assertRaises(s.Hata):
            self.otur(A)

    def test_en_uzun_istek_sinira_sigar(self):
        veri = dict(okul="Ş" * 80, ders="Ş" * 40, hedef="Ş" * 90, dakika=25, tarz="sohbet", baska=True, onay=True,
                    cihaz=A, engeller=["a" * 16] * s.EN_COK_ENGEL, salon="a" * 8, anahtar="x" * 32)
        self.assertLess(len(json.dumps(veri, ensure_ascii=False).encode()), 4096)


class KendiyleEslesme(Temel):
    def gor(self, k):
        k["gorulme"] = self.an
        return s.gorunum(k)["durum"]

    def test_ayni_cihaz_kendiyle_eslesmez(self):
        a, b = self.otur(A), self.otur(A)
        self.assertEqual((self.gor(a), self.gor(b)), ("bekliyor", "bekliyor"))
        self.assertEqual(self.otur(B)["durum"], "masada")      # başkasıyla eşleşebilir

    def test_ayni_cihazin_terk_edilen_masasi_kalkar(self):
        a = self.otur(A)
        self.an += 10
        b = self.otur(A)
        self.assertEqual((a["durum"], b["durum"]), ("disarida", "bekliyor"))
        self.otur(B)
        self.assertEqual(b["durum"], "masada")

    def test_baska_tarayicida_birakilan_masayla_eslesmez(self):
        self.otur(A, ag=b"ev")                                 # Instagram'ın içinden girdi, sonra Safari'ye geçti
        for _ in range(40):
            self.an += 2.5
            k = self.otur(B, ag=b"ev") if _ == 3 else k if _ > 3 else None
            if k:
                self.assertEqual(self.gor(k), "bekliyor")

    def test_ayni_agdaki_iki_ogrenci_eslesir(self):
        a = self.otur(A, ag=b"kampus")
        self.an += 60                                          # sekmesi arkada, dakikada bir soruyor
        b = self.otur(B, ag=b"kampus")
        self.assertEqual(b["durum"], "bekliyor")
        self.an += 2
        self.assertEqual((self.gor(a), b["durum"]), ("masada", "masada"))

    def test_farkli_agda_arkadaki_sekme_hemen_eslesir(self):
        self.otur(A)
        self.an += 60
        self.assertEqual(self.otur(B)["durum"], "masada")

    def test_haber_isteyip_cikan_ayni_agda_da_eslesir(self):
        s.haberler.clear()
        a = self.otur(A, ag=b"kampus")
        s.haberler[a["kod"]] = {"adres": "x", "okul_key": a["okul_key"], "baska": False, "engelli": set(), "an": self.an}
        self.an += 60
        self.assertEqual(self.otur(B, ag=b"kampus")["durum"], "masada")
        self.assertEqual(s.haber_kuyrugu.get_nowait(), "x")


class Sikayet(Temel):
    def test_karsi_taraf_kalksa_da_yazdiklari_eklenir(self):
        a, b = self.molada()
        self.yaz(a, "benim mesajım")
        self.yaz(b, "rahatsız edici")
        s.kalk(b)
        self.assertEqual(s.gorunum(a)["mesajlar"], [])         # kapanan masada gösterilmez
        s.ayril({"bildir": True, "neden": "hakaret", "aciklama": "satır\nsonu"}, a)
        (k,) = self.sikayetler()
        self.assertEqual((k["mesajlar"], k["hedef"], k["kod"], k["aciklama"]),
                         (["rahatsız edici"], "Konu tekrarı", s.cihaz_kodu(B), "satır sonu"))
        self.assertNotIn("benim mesajım", self.cikti.getvalue())

    def test_yalniz_engelde_kayit_yok(self):
        a, b = self.molada()
        self.yaz(b, "merhaba")
        s.ayril({"bildir": True}, a)
        self.assertEqual(self.sikayetler(), [])
        self.assertNotIn("merhaba", self.cikti.getvalue())

    def test_gosterilmeyen_ipucu_eklenmez(self):
        a, b = self.molada()
        s.oy({"ad": "tanis"}, b)
        s.ipucu({"metin": "Mavi çanta"}, b)
        s.ayril({"bildir": True, "neden": "diger"}, a)
        self.assertIsNone(self.sikayetler()[0]["ipucu"])

    def test_gecersiz_neden(self):
        a, _ = self.molada()
        with self.assertRaises(s.Hata):
            s.ayril({"bildir": True, "neden": "yok"}, a)
        self.assertEqual(a["durum"], "masada")

    def test_on_dakikada_silinir(self):
        a, b = self.molada()
        self.yaz(b, "merhaba")
        m = a["masa"]
        s.kalk(b)
        self.an += s.SILME_SURESI
        s.supur()
        self.assertEqual((m["mesajlar"], s.kisiler), ([], {}))


class Haber(Temel):
    ADRES = "https://fcm.googleapis.com/fcm/send/abcdefghijklmnop"

    def setUp(self):
        super().setUp()
        self.an = 1e9 - 1e9 % 86400 + 12 * 3600        # Türkiye'de 15.00
        s.haberler.clear()
        self.giden()

    def giden(self):
        l = []
        while not s.haber_kuyrugu.empty():
            l.append(s.haber_kuyrugu.get())
        return l

    def iste(self, cihaz, **ek):
        """Haber ister ve gider."""
        k = self.otur(cihaz, **ek)
        s.haber({"adres": self.ADRES + cihaz[0]}, k)
        s.kalk(k)
        return k

    def bekle(self, k, sn=s.HABER_BEKLE):
        self.an += sn
        return s.gorunum(k)

    def test_ayni_okul_bir_kez(self):
        self.iste(A)
        b = self.otur(B)
        self.assertEqual((s.gorunum(b)["haber"], self.giden()), (0, []))      # hemen vazgeçebilir
        self.assertEqual((self.bekle(b)["haber"], self.giden()), (1, [self.ADRES + "a"]))
        self.assertEqual((self.bekle(b)["haber"], self.giden(), s.haberler), (1, [], {}))
        s.kalk(b)
        self.bekle(self.otur(C))
        self.assertEqual(self.giden(), [])

    def test_baska_okul_iki_taraf_isterse(self):
        self.iste(A, okul="Boğaziçi")
        self.iste(B, okul="Boğaziçi", baska=True)
        k = self.otur(C)
        self.assertEqual(self.bekle(k)["haber"], 0)
        s.baska_ac({}, k)
        self.assertEqual((s.gorunum(k)["haber"], self.giden()), (1, [self.ADRES + "b"]))

    def test_deneme_okulu_ayri(self):
        self.iste(A, okul="Yayin Kontrol x", baska=True)
        self.assertEqual(self.bekle(self.otur(B, baska=True))["haber"], 0)

    def test_engellenene_gitmez(self):
        a, b = self.otur(A), self.otur(B)
        engel = s.ayril({"bildir": True}, a)["engel"]
        s.kalk(b)
        self.iste(A, engeller=[engel])
        b = self.otur(B)
        self.assertEqual(self.bekle(b)["haber"], 0)
        s.kalk(b)
        s.haberler.clear()
        self.iste(B, iz=b"y")
        self.assertEqual(self.bekle(self.otur(A, engeller=[engel]))["haber"], 0)

    def test_masadakine_gece_ve_suresi_gecene_gitmez(self):
        k = self.otur(A, okul="Boğaziçi")
        s.haber({"adres": self.ADRES}, k)
        s.haberler[k["kod"]]["okul_key"] = s.sade(s.OKUL_ADLARI["odtu"])
        b = self.otur(B)
        self.assertEqual(self.bekle(b)["haber"], 0)                          # A sayfada, kendisi bekliyor
        s.kalk(k), s.kalk(b)
        self.an += 12 * 3600                                                 # gece 03.00
        self.assertEqual(self.bekle(self.otur(B))["haber"], 0)
        self.assertEqual(len(s.haberler), 1)
        self.an += 12 * 3600
        s.supur()
        self.assertEqual(s.haberler, {})

    def test_sayfadan_yeni_cikan_eslesince_haber_alir(self):
        a = self.otur(A)
        s.haber({"adres": self.ADRES}, a)
        self.an += 30                                                        # Vazgeç'e basmadan çıktı
        b = self.otur(B)
        self.assertEqual((a["durum"], b["durum"]), ("masada", "masada"))
        self.assertEqual((self.giden(), s.haberler), ([self.ADRES], {}))

    def test_istek_son_okulu_izler(self):
        self.iste(A, okul="Boğaziçi")
        s.kalk(self.otur(A))
        k = self.otur(B, okul="Boğaziçi")
        self.assertEqual(self.bekle(k)["haber"], 0)
        s.kalk(k)
        self.assertEqual(self.bekle(self.otur(B))["haber"], 1)

    def test_iptal_ve_anahtar(self):
        k = self.otur(A)
        self.assertEqual(s.haber({}, k), {"bildirim_anahtari": s.webpush.ACIK})
        s.haber({"adres": self.ADRES}, k)
        self.assertTrue(s.gorunum(k)["haberim"])
        s.haber({"iptal": True}, k)
        self.assertFalse(s.gorunum(k)["haberim"])
        s.kalk(k)
        with self.assertRaises(s.Hata):
            s.haber({"adres": self.ADRES}, k)

    def test_yalniz_bildirim_servislerine_istek(self):
        g = s.webpush.adres_gecerli
        for iyi in (self.ADRES, "https://web.push.apple.com/QABCDEFGH", "https://wns2-am3p.notify.windows.com/w/?token=abc",
                    "https://updates.push.services.mozilla.com/wpush/v2/x"):
            self.assertTrue(g(iyi), iyi)
        for kotu in (None, 5, "", "http://fcm.googleapis.com/fcm/send/abc", "https://fcm.googleapis.com:8080/fcm/send/abc",
                     "https://fcm.googleapis.com@kotu.com/fcm/send", "https://kotu@fcm.googleapis.com/fcm/send", "https://kotu.com/push.apple.com/x",
                     "https://kotupush.apple.com.kotu.com/x", "https://xpush.apple.com/abcdefgh", "https://localhost/abcdefghijkl",
                     "https://169.254.169.254/latest/meta", "https://fcm.googleapis.com/a b", "https://fcm.googleapis.com/a\r\nX: y",
                     "https://fcm.googleapis.com\\@kotu.com/abc", "https://[::1]/abcdefghijklm", "https://fcm.googleapis.com/" + "x" * 1024):
            self.assertFalse(g(kotu), kotu)

    def test_tek_adres_listeyi_dolduramaz(self):
        sayi = 0
        for _ in range(24 * 4):                                              # 24 saat, 15 dakikada bir 100 istek
            s.supur()
            sayi += sum(s.izin(s.haber_kovalari, b"ip", 1 / 20, 30) for _ in range(100))
            self.an += 900
        self.assertLess(sayi, s.EN_COK_HABER)
        self.assertTrue(s.izin(s.haber_kovalari, b"baska ip", 1 / 20, 30))

    def test_jeton_bellegi_sinirli(self):
        for i in range(120):
            s.webpush.jeton(f"x{i}.push.apple.com")
        self.assertLessEqual(len(s.webpush.jetonlar), 51)

    def test_imza_resmi_ornek(self):                                         # RFC 6979 A.2.5, SHA-256, "sample"
        w = s.webpush
        d = 0xC9AFA9D845BA75166B5C215767B1D6934E50C3DB36E89B127B8A622B120F6721
        self.assertEqual(w.carp(d, w.G), (0x60FED4BA255A9D31C961EB74C6356D68C049B8923B61FA6CE669622E60F29FB6,
                                          0x7903FE1008B8BC99A41AE9E95628BC64F2F1B20C2D7E9F5177A3C294D4462299))
        self.assertEqual(w.imzala(b"sample", d, 0xA6E3C57DD01ABE90086538398355DD4C3B17AA873382B0F24D6129493D8AAD60).hex().upper(),
                         "EFD48B2AACB6A8FD1140DD9CD45E81D69D2C877B56AAF991C34D0EA84EAF3716"
                         "F7CB1C942D657C41D436C7A1B6E29F65F3E900DBB9AFF4064DC4AB2F843ACDA8")


class OrtakSalon(Temel):
    def salon(self, k, bilinen=""):
        self.an += 1                       # liste saniyede bir yenilenir
        return s.salon(k, bilinen)

    def test_bekleyen_ve_calisan_sayilir_ayrilan_cikar(self):
        a, b, c = self.otur(A), self.otur(B), self.otur(C, okul="Ege Üniversitesi")
        self.assertEqual((a["durum"], c["durum"]), ("masada", "bekliyor"))
        g = self.salon(c)
        self.assertEqual((g["salon"]["kisi"], len(g["salon"]["yerler"])), (3, 2))
        self.assertNotIn(c["yer"], [y[0] for y in g["salon"]["yerler"]])
        s.kalk(a)
        s.kalk(b)
        self.assertEqual(self.salon(c)["salon"], {"iz": mock.ANY, "kisi": 1, "yerler": []})

    def test_sessizce_giden_bekleyen_cikar(self):
        self.otur(A)
        c = self.otur(C, okul="Ege Üniversitesi")
        self.an += s.BEKLEYEN_ZAMAN_ASIMI
        c["gorulme"] = self.an
        self.assertEqual(self.salon(c)["salon"]["kisi"], 1)

    def test_yalnizca_karakter_gider(self):
        a = self.otur(A, hedef="Gizli hedef")
        c = self.otur(C, okul="Ege Üniversitesi")
        g = self.salon(c)
        (yer, sifat, hayvan), = g["salon"]["yerler"]
        self.assertEqual(f"{s.SIFATLAR[sifat]} {s.HAYVANLAR[hayvan]}", a["rumuz"])
        self.assertNotIn(yer, (a["id"], a["anahtar"], a["kod"]))
        self.assertEqual(set(g), {"yerim", "salon"})

    def test_degismeyince_yeniden_gonderilmez(self):
        a, c = self.otur(A), self.otur(C, okul="Ege Üniversitesi")
        iz = self.salon(c)["salon"]["iz"]
        self.assertNotIn("salon", self.salon(c, iz))
        s.kalk(a)
        self.assertIn("salon", self.salon(c, iz))

    def test_deneme_okulu_ayri(self):
        self.otur(A, okul="yayin kontrol")
        c = self.otur(C)
        self.assertEqual(self.salon(c)["salon"]["kisi"], 1)

    def test_kalabalikta_liste_sinirli_sayi_tam(self):
        for i in range(60):
            self.otur(f"{i:032x}", okul=f"Deneme Okulu {i}")
        c = self.otur(C)
        g = self.salon(c)["salon"]
        self.assertEqual((g["kisi"], len(g["yerler"])), (61, s.SALON_YERI - 1))

    def test_her_rumuzun_cizimi_var(self):
        sayfa = s.SAYFA.read_text(encoding="utf-8")
        self.assertEqual((len(s.SIFATLAR), len(s.HAYVANLAR)), (12, 12))
        for i, ad in enumerate(s.HAYVANLAR):
            self.assertIn(f'<g id="h{i}" data-ad="{ad}">', sayfa)
        for ad in [f"g{i}" for i in range(5)] + ["u6", "u7", "u8", "u9", "u10", "u11", "e4", "e5"]:
            self.assertIn(f'<g id="{ad}">', sayfa)


class MasaSaati(Temel):
    def test_takvim(self):
        gun = 1e9 - 1e9 % 86400                                              # 9 Eylül 2001 00.00 UTC
        for saat, bekle in ((17.9, "20010909"), (18, "20010910"), (21.5, "20010910")):
            self.an = gun + saat * 3600
            t = s.takvim().decode()
            self.assertIn(f"\r\nDTSTART:{bekle}T180000Z\r\n", t)
            self.assertTrue(all(len(x.encode()) <= 75 for x in t.split("\r\n")))

    def test_sayfadaki_saat_ayni(self):
        sayfa = s.SAYFA.read_text(encoding="utf-8")
        self.assertIn(f"MASA_SAATI = {s.MASA_SAATI},", sayfa)
        self.assertEqual(sayfa.count(f"En yoğun aralık: {s.MASA_SAATI}.00–01.30"), 2)
        self.assertIn(f"Her akşam {s.MASA_SAATI}.00", sayfa)


class Suzgec(Temel):
    def test_gunluk_sozler_gecer(self):
        okullar = [o["ad"] for o in json.loads(s.OKUL_DOSYASI.read_text(encoding="utf-8"))]
        for m in okullar + ["sık sık", "SIK SIK", "çok sıkıldım", "cok sikildim", "sikici ders", "götür", "seksen soru",
                            "HCl(aq) çözeltisi", "I got it", "sürtünme", "bu ders seni öldürecek", "çıplak göz", "Taşacak",
                            "cinsel sağlık", "RabbitMQ", "MK Atatürk", "a b c şıkları", "Moby Dick", "piknik", "sülaleniz"]:
            self.assertFalse(kotu_soz_var(m), m)

    def test_kotu_sozler_durur(self):
        for m in ["orospu", "0r0spu", "o r o s p u", "s.i.k.t.i.r", "siktiiir", "SİKTİR", "SIKTIR", "a.m.k", "piç", "o.ç",
                  "götünü", "seni bulup öldürürüm", "çok seksisin", "çıplak foto at", "fuck you", "kendini öldür"]:
            self.assertTrue(kotu_soz_var(m), m)

    def test_her_alanda_calisir(self):
        a, _ = self.molada()
        s.oy({"ad": "tanis"}, a)
        for is_ in (lambda: self.otur(C, okul="orospu okulu"), lambda: self.otur(C, ders="amk"), lambda: self.otur(C, hedef="siktir"),
                    lambda: self.yaz(a, "siktir"), lambda: s.ipucu({"metin": "amk"}, a)):
            with self.assertRaisesRegex(s.Hata, "Küfür"):
                is_()


class Gizlilik(Temel):
    def test_adres_yerlesir_ve_kacislanir(self):
        with mock.patch.dict(s.os.environ, {"ILETISIM_EPOSTA": "<b>x@ornek.test"}):
            for dosya in (s.GIZLILIK, s.COCUK):
                sayfa = s.oku.__wrapped__(dosya, 0)[0].decode()
                self.assertIn("&lt;b&gt;x@ornek.test", sayfa)
                self.assertNotIn("{{", sayfa)


class Bildirim(Temel):
    def setUp(self):
        super().setUp()
        s.haber_bekleyen.clear()
        self.istekler, self.hatalar, self.uykular = [], [], []
        for hedef, ad, yeni in ((s, "BILDIRIM_ADRESI", "https://ornek.invalid/gizli-ad"), (s.urllib.request, "urlopen", self.ac),
                                (s.time, "sleep", self.uyu)):
            y = mock.patch.object(hedef, ad, yeni)
            y.start()
            self.addCleanup(y.stop)

    def ac(self, istek, timeout):
        self.istekler.append(istek)
        if self.hatalar:
            raise self.hatalar.pop()
        return contextlib.nullcontext()

    def uyu(self, sn):
        self.uykular.append(sn)

    def sikayet(self, okul="ODTÜ"):
        with mock.patch.object(s.threading, "Thread") as t:
            a, b = self.otur(A, okul=okul), self.otur(B, okul=okul, hedef="Gizli hedef")
            s.ayril({"bildir": True, "neden": "hakaret", "aciklama": "gizli açıklama"}, a)
            s.kisiler.clear()
        return t

    def test_disariya_yalnizca_sayi_gider(self):
        t = self.sikayet()
        self.assertEqual(t.call_count, 1)
        s.haber_dongusu(False)
        self.assertEqual([x.data.decode() for x in self.istekler], ["1 yeni şikâyet var. Render kayıtlarında SIKAYET diye ara."])
        self.assertTrue(all(x.isascii() for x in self.istekler[0].headers.values()))
        self.assertEqual(s.haber_bekleyen, {})

    def test_art_arda_gelenler_toplanir(self):
        self.assertEqual([self.sikayet().call_count for _ in range(3)], [1, 0, 0])
        s.haber_dongusu(False)
        self.assertEqual(len(self.istekler), 1)
        self.assertIn(b"3 yeni", self.istekler[0].data)

    def test_deneme_ayri_sayilir(self):
        self.sikayet("Yayin Kontrol 1")
        self.assertEqual(s.haber_bekleyen, {True: 1})

    def test_gonderilemezse_sayi_kaybolmaz_adres_yazilmaz(self):
        self.sikayet()
        self.hatalar = [OSError("https://ornek.invalid/gizli-ad")] * 3
        s.haber_dongusu(False)
        self.assertEqual(len(self.istekler), 4)
        self.assertIn(b"1 yeni", self.istekler[-1].data)
        self.assertIn("BILDIRIM-GONDERILEMEDI OSError", self.cikti.getvalue())
        self.assertNotIn("gizli-ad", self.cikti.getvalue())

    def test_adres_yoksa_sessiz(self):
        with mock.patch.object(s, "BILDIRIM_ADRESI", ""):
            self.assertEqual(self.sikayet().call_count, 0)
        self.assertEqual(len(self.sikayetler()), 1)


if __name__ == "__main__":
    unittest.main()
