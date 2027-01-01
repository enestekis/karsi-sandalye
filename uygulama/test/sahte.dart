import 'package:karsi_sandalye/cihaz.dart';
import 'package:karsi_sandalye/sunucu.dart';

class SahteCihaz implements Cihaz {
  (DateTime, String, String)? bildirim;
  bool ekranAcik = false, tamZamanli = true, bildirimIzni = true;
  int titredi = 0, kurulan = 0;
  @override
  Future<void> hazirla() async {}
  @override
  Future<bool> bildirimIzniIste() async => bildirimIzni;
  @override
  Future<void> bildirimKur(DateTime an, String baslik, String metin) async {
    kurulan++;
    bildirim = (an, baslik, metin);
  }

  @override
  Future<bool> tamZamanliMi() async => tamZamanli;
  @override
  Future<void> tamZamanliIste() async => tamZamanli = true;
  @override
  Future<void> bildirimSil() async => bildirim = null;
  @override
  Future<void> ekraniAcikTut(bool acik) async => ekranAcik = acik;
  @override
  void titret() => titredi++;
}

class SahteSunucu extends Sunucu {
  Map<String, dynamic> yanit = {};
  Map<String, Object?> son = {};
  SunucuHatasi? hata;
  @override
  Future<Map<String, dynamic>> iste(String yol, Map<String, Object?> veri) async {
    son = veri;
    return hata == null ? {...yanit} : throw hata!;
  }
}
