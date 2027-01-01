import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cihaz.dart';
import 'sunucu.dart';

/// Formda yazılanlar. Yalnızca bellekte durur, telefona kaydedilmez.
class FormBilgisi {
  String okul = '', ders = '', hedef = '', tarz = 'sohbet';
  int dakika = 25;
  bool baska = false, onay = false;
}

/// Her gün değişen rastgele kod: telefonları ayırt eder ama kimseyi günler boyunca izlemez.
String gunlukKod(SharedPreferences depo, DateTime an) {
  final gun = '${an.year}-${an.month}-${an.day}';
  final kayit = depo.getString('gunluk-kod')?.split(' ');
  if (kayit != null && kayit.first == gun) return kayit.last;
  final kod = Random.secure().nextInt(1 << 32).toRadixString(36);
  unawaited(depo.setString('gunluk-kod', '$gun $kod'));
  return kod;
}

/// Bu telefonun rastgele kodu; engelin kalıcı olmasını sağlar. Kim olduğunu söylemez, sunucu yalnızca özetini tutar.
String kaliciKod(SharedPreferences depo) {
  final kayit = depo.getString('cihaz') ?? '';
  if (RegExp(r'^[0-9a-f]{32}$').hasMatch(kayit)) return kayit;
  final r = Random.secure();
  final kod = [for (var i = 0; i < 16; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
  unawaited(depo.setString('cihaz', kod));
  return kod;
}

/// Masanın durumu ve sunucuyla eşitlenmesi. Kurallar sunucudadır; burası gösterir ve sorar.
class Masa extends ChangeNotifier {
  Masa(this.sunucu, this.cihaz, this.depo);
  final Sunucu sunucu;
  final Cihaz cihaz;
  final SharedPreferences depo;
  FormBilgisi form = FormBilgisi();

  Map<String, dynamic> g = {'durum': 'disarida'};
  bool baglantiYok = false, mesgul = false;

  /// Telefon bildirimi geciktirebilir; ekranda düzeltme düğmesi çıkar (yalnızca Android).
  bool bildirimGecikir = false;
  String? formHatasi;
  DateTime? bitis, tekBitis;

  /// Artınca buluşma penceresi kendiliğinden açılır.
  final pencereAc = ValueNotifier(0);

  /// Artınca tam zamanlı bildirim izninin nedenini anlatan pencere açılır.
  final zamanIzniAc = ValueNotifier(0);

  /// Şikâyet penceresi açıkken buluşma penceresi üstüne açılmasın.
  bool sikayetAcik = false;

  String? _anahtar;
  int _sira = 0, _cizilen = 0, _yolda = 0;
  DateTime _sonEsitleme = DateTime(0);
  DateTime? _bildirimAni;
  bool _onde = true, _ekranAcik = false, _bitti = false;
  Timer? _saat;

  String get durum => g['durum'] as String;
  bool get disarida => durum == 'disarida';
  bool get bekliyor => durum == 'bekliyor';
  String? get evre => g['evre'] as String?;
  bool get canli => durum == 'masada' && (evre == 'calisma' || evre == 'mola');
  bool get mola => evre == 'mola';
  Map<String, dynamic> get es => g['es'] as Map<String, dynamic>? ?? const {};
  Map<String, dynamic> get oy => g['oy'] as Map<String, dynamic>? ?? const {};
  bool get tanisma => g['tanisma'] == true;
  bool get kurallarTamam => depo.getBool('kurallar') ?? false;

  Future<void> kurallariKabulEt() async {
    await depo.setBool('kurallar', true);
    notifyListeners();
  }

  /// Kural onayını geri çeker ve telefonda tutulan her şeyi siler. Uygulama ilk açılışa döner.
  Future<void> bilgileriSil() async {
    tekAyarla(null);
    for (final k in ['kurallar', 'anahtar', 'cihaz', 'engeller', 'gunluk-kod', 'tek', 'zaman-izni']) {
      await depo.remove(k);
    }
    if (_bitti) return;
    _anahtar = null;
    form = FormBilgisi();
    formHatasi = null;
    g = {'durum': 'disarida'};
    sunucu.cihazKodu = gunlukKod(depo, DateTime.now());
    notifyListeners();
  }

  void basla() {
    sunucu.cihazKodu = gunlukKod(depo, DateTime.now());
    unawaited(_zamanIzniBak());
    _anahtar = depo.getString('anahtar');
    final tek = depo.getInt('tek');
    if (tek != null) tekBitis = DateTime.fromMillisecondsSinceEpoch(tek);
    if (_anahtar != null) unawaited(eylem('durum'));
    _saat = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_onde && DateTime.now().difference(_sonEsitleme) >= _sorguArasi) esitle();
    });
  }

  @override
  void dispose() {
    _bitti = true;
    _saat?.cancel();
    pencereAc.dispose();
    zamanIzniAc.dispose();
    super.dispose();
  }

  /// Uygulama öne gelince beklemeden eşitle; arkadayken sorma.
  void oneGeldi(bool onde) {
    _onde = onde;
    if (!onde) return;
    esitle();
    unawaited(_zamanIzniBak());
  }

  Future<void> _zamanIzniBak() async {
    final gecikir = !await cihaz.tamZamanliMi();
    if (_bitti || gecikir == bildirimGecikir) return;
    bildirimGecikir = gecikir;
    _bildirimAni = null; // izin değişti: kurulu bildirimi yeniden kur
    _bildirimiAyarla();
    notifyListeners();
  }

  /// Sunucunun aylık veri sınırı için: sohbette sık, sessizce çalışırken seyrek sor.
  Duration get _sorguArasi {
    final ms = bekliyor
        ? 2500
        : evre == 'mola'
        ? (g['sohbet'] == true ? 1500 : 4000)
        : evre == 'calisma'
        ? (bitis!.difference(DateTime.now()).inSeconds > 5 ? 5000 : 1500)
        : 15000;
    return Duration(milliseconds: ms);
  }

  void esitle() {
    if (_anahtar == null || disarida || _yolda > 0) return;
    unawaited(eylem('durum'));
  }

  /// Hatayı çağırana bildirir. Ekranda ayrıca gösterilmeyecekse [eylem] kullanılır.
  Future<void> iste(String yol, [Map<String, Object?> veri = const {}]) async {
    final no = ++_sira;
    _yolda++;
    _sonEsitleme = DateTime.now();
    try {
      final y = await sunucu.iste(yol, {...veri, 'anahtar': _anahtar});
      if (_bitti) return;
      baglantiYok = false;
      if (y['anahtar'] case final String a) {
        _anahtar = a;
        unawaited(depo.setString('anahtar', a));
      }
      if (y['engel'] case final String e) _engelEkle(e);
      // Geciken eski yanıtlar ekranı geri almasın
      if (no > _cizilen) {
        _cizilen = no;
        _isle(y);
      }
    } on SunucuHatasi catch (h) {
      if (_bitti) return;
      baglantiYok = h.kopuk;
      if (h.kod == 401) {
        final masadaydi = !disarida;
        _anahtar = null;
        unawaited(depo.remove('anahtar'));
        _isle({'durum': 'disarida'});
        if (masadaydi) formHatasi = h.mesaj;
      }
      notifyListeners();
      rethrow;
    } finally {
      _yolda--;
    }
  }

  List<String> get _engeller => depo.getStringList('engeller') ?? const [];

  /// Engellenenlerin kodları bu telefonda durur, masaya otururken sunucuya bildirilir. Sunucu en çok 100 tane kabul eder.
  void _engelEkle(String kod) {
    final l = [..._engeller.where((e) => e != kod), kod];
    unawaited(depo.setStringList('engeller', l.sublist(max(0, l.length - 100))));
  }

  /// Masadan kaldırır ve kalıcı engeller; [neden] verilirse şikâyeti de sunucuya bildirir.
  Future<void> engelle({String? neden, String aciklama = ''}) =>
      iste('ayril', {'bildir': true, if (neden != null) ...{'neden': neden, 'aciklama': aciklama}});

  Future<void> eylem(String yol, [Map<String, Object?> veri = const {}]) async {
    try {
      await iste(yol, veri);
    } on SunucuHatasi {
      // Masanın durumu değişmiş olabilir: yeniden sor. Bağlantı yoksa zamanlayıcı zaten deneyecek.
      if (yol != 'durum' && !baglantiYok) await eylem('durum');
    }
  }

  Future<void> otur() async {
    formHatasi = null;
    mesgul = true;
    notifyListeners();
    try {
      await iste('otur', {
        'okul': form.okul,
        'ders': form.ders,
        'hedef': form.hedef,
        'dakika': form.dakika,
        'tarz': form.tarz,
        'baska': form.baska,
        'onay': form.onay,
        'cihaz': kaliciKod(depo),
        'engeller': _engeller,
      });
      unawaited(_izinleriIste());
    } on SunucuHatasi catch (h) {
      if (_bitti) return;
      _isle({'durum': 'disarida'});
      formHatasi = h.mesaj;
    } finally {
      mesgul = false;
      if (!_bitti) notifyListeners();
    }
  }

  /// Bildirim izni verildiyse ama Android tam zamanında göstermeye izin vermiyorsa nedenini bir kez anlatır.
  /// Geciken bildirim 10 dakikalık molayı tümüyle kaçırtabilir. Reddedene yalnızca ekrandaki düğme kalır.
  Future<void> _izinleriIste() async {
    if (!await cihaz.bildirimIzniIste() || _bitti) return;
    await _zamanIzniBak();
    if (_bitti || !bildirimGecikir || !(bekliyor || canli) || (depo.getBool('zaman-izni') ?? false)) return;
    unawaited(depo.setBool('zaman-izni', true));
    zamanIzniAc.value++;
  }

  void baskaOkullaraBak() {
    form.baska = true;
    unawaited(eylem('baska'));
  }

  /// Beklerken tek başına sayaç; yalnızca bu telefonda işler.
  void tekAyarla(DateTime? an) {
    tekBitis = an;
    if (an == null) {
      unawaited(depo.remove('tek'));
    } else {
      unawaited(depo.setInt('tek', an.millisecondsSinceEpoch));
    }
    _bildirimiAyarla();
    notifyListeners();
  }

  void _isle(Map<String, dynamic> yeni) {
    final eski = g;
    g = yeni;
    bitis = canli ? DateTime.now().add(Duration(milliseconds: ((g['kalan'] as num) * 1000).round())) : null;
    if (eski['durum'] == 'bekliyor' && durum == 'masada') cihaz.titret();
    if (form.ders.isEmpty && g['ders'] != null) {
      // Uygulama yeniden açıldıysa formu masadan doldur
      form
        ..okul = g['okul'] as String
        ..ders = g['ders'] as String
        ..hedef = g['hedef'] as String
        ..dakika = g['sure'] as int
        ..tarz = g['tarz'] as String
        ..baska = g['baska'] as bool
        ..onay = true;
    }
    if (tekBitis != null && !bekliyor) tekAyarla(null);
    if (bekliyor != _ekranAcik) {
      _ekranAcik = bekliyor; // kilitlenirse eşleşme gelmez
      unawaited(cihaz.ekraniAcikTut(bekliyor));
    }
    _bildirimiAyarla();

    // Tanışmak isteyince, istek karşılıklı olunca ve karşıdakinin ipucu gelince pencere açılır
    if (mola && eski['evre'] == 'mola') {
      final eskiOy = eski['oy'] as Map<String, dynamic>;
      final ilkIstek = oy['tanis'] == true && eskiOy['tanis'] != true;
      final karsilikli = tanisma && eski['tanisma'] != true;
      final yeniIpucu = g['es_ipucu'] != null && g['es_ipucu'] != eski['es_ipucu'];
      if (ilkIstek || karsilikli || yeniIpucu) pencereAc.value++;
    }
    notifyListeners();
  }

  void _bildirimiAyarla() {
    final an = canli ? bitis : (bekliyor && (tekBitis?.isAfter(DateTime.now()) ?? false) ? tekBitis : null);
    if (an == null) {
      if (_bildirimAni != null) unawaited(cihaz.bildirimSil());
      _bildirimAni = null;
      return;
    }
    // Her eşitlemede birkaç yüz milisaniye oynar; yalnızca gerçekten değişince yeniden kur
    if (_bildirimAni != null && an.difference(_bildirimAni!).inSeconds.abs() < 3) return;
    _bildirimAni = an;
    final (baslik, metin) = !canli
        ? ('Süreyi tamamladın', 'Biraz mola ver. Masan hâlâ açık.')
        : mola
        ? ('Mola bitti', 'Bir tur daha çalışmak istersen yeniden masaya otur.')
        : ('Mola zamanı', 'Birlikte ${g['dakika']} dakikayı tamamladınız.');
    unawaited(cihaz.bildirimKur(an, baslik, metin));
  }
}
