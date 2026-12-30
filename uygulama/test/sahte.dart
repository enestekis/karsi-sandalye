import 'package:karsi_sandalye/cihaz.dart';
import 'package:karsi_sandalye/sunucu.dart';

class SahteCihaz implements Cihaz {
  (DateTime, String, String)? bildirim;
  bool ekranAcik = false;
  int titredi = 0, kurulan = 0;
  @override
  Future<void> hazirla() async {}
  @override
  Future<void> bildirimIzniIste() async {}
  @override
  Future<void> bildirimKur(DateTime an, String baslik, String metin) async {
    kurulan++;
    bildirim = (an, baslik, metin);
  }

  @override
  Future<void> bildirimSil() async => bildirim = null;
  @override
  Future<void> ekraniAcikTut(bool acik) async => ekranAcik = acik;
  @override
  void titret() => titredi++;
}

class SahteSunucu extends Sunucu {
  Map<String, dynamic> yanit = {};
  SunucuHatasi? hata;
  @override
  Future<Map<String, dynamic>> iste(String yol, Map<String, Object?> veri) async => hata == null ? {...yanit} : throw hata!;
}
