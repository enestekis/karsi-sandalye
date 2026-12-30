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
        self.an = 1e9
        y = mock.patch.object(s.time, "time", lambda: self.an)
        y.start()
        self.addCleanup(y.stop)
        self.cikti = io.StringIO()
        c = contextlib.redirect_stdout(self.cikti)
        c.__enter__()
        self.addCleanup(c.__exit__, None, None, None)

    def otur(self, cihaz, k=None, iz=None, **ek):
        veri = dict(okul="ODTÜ", ders="Fizik", hedef="", dakika=25, tarz="sohbet", onay=True, cihaz=cihaz) | ek
        return s.kisiler[s.otur(veri, k, iz or cihaz.encode())["anahtar"]]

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
                    cihaz=A, engeller=["a" * 16] * s.EN_COK_ENGEL, anahtar="x" * 32)
        self.assertLess(len(json.dumps(veri, ensure_ascii=False).encode()), 4096)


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
