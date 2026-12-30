import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Site ile uygulama aynı sunucuya bağlanır; bu yüzden herkes aynı havuzdadır.
/// Denemek için: flutter run --dart-define=SUNUCU=http://127.0.0.1:8000
const sunucuAdresi = String.fromEnvironment(
  'SUNUCU',
  defaultValue: 'https://karsi-sandalye.onrender.com',
);

class SunucuHatasi implements Exception {
  const SunucuHatasi(this.mesaj, [this.kod = 0]);
  final String mesaj;

  /// HTTP kodu; sunucuya hiç ulaşılamadıysa 0.
  final int kod;
  bool get kopuk => kod == 0;

  @override
  String toString() => mesaj;
}

class Sunucu {
  Sunucu([this.adres = sunucuAdresi]);
  final String adres;

  /// Aynı kütüphane ağındaki telefonları ayırt eder. Sunucu engeli ağ adresi ve bu bilgiyle tanır;
  /// herkes aynı görünürse bir kişiyi engellemek diğerlerini de engellerdi.
  set cihazKodu(String kod) => _istemci.userAgent = 'KarsiSandalye-Uygulama/1.0 ($kod)';
  final _istemci = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'KarsiSandalye-Uygulama/1.0';

  Future<Map<String, dynamic>> iste(String yol, Map<String, Object?> veri) async {
    try {
      return await _gonder(yol, veri).timeout(const Duration(seconds: 12));
    } on SunucuHatasi {
      rethrow;
    } catch (_) {
      throw const SunucuHatasi('Sunucuya ulaşılamadı. Bağlantını kontrol edip yeniden dene.');
    }
  }

  Future<Map<String, dynamic>> _gonder(String yol, Map<String, Object?> veri) async {
    final istek = await _istemci.postUrl(Uri.parse('$adres/api/$yol'));
    final govde = utf8.encode(jsonEncode(veri));
    istek.headers.contentType = ContentType.json;
    istek.contentLength = govde.length;
    istek.add(govde);
    final yanit = await istek.close();
    final sonuc = jsonDecode(await utf8.decodeStream(yanit)) as Map<String, dynamic>;
    if (yanit.statusCode != 200) {
      throw SunucuHatasi(sonuc['hata'] as String? ?? 'Bir sorun oluştu. Yeniden dene.', yanit.statusCode);
    }
    return sonuc;
  }

  void kapat() => _istemci.close(force: true);
}
