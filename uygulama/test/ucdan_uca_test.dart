/// Uygulamanın gerçek ekranlarını gerçek sunucuya karşı kullanır; karşı sandalyede site kullanıcısı oturur.
/// Önce: python sunucu.py --port 8141 --hiz 20
/// Sonra: flutter test test/ucdan_uca_test.dart --dart-define=SUNUCU=http://127.0.0.1:8141
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karsi_sandalye/main.dart';
import 'package:karsi_sandalye/masa.dart';
import 'package:karsi_sandalye/sunucu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sahte.dart';

/// Tarayıcıdaki sayfanın gönderdiği başlıklarla aynı isteği yapar.
class Site {
  final _i = HttpClient()..userAgent = 'Mozilla/5.0 (site)';
  String? anahtar;
  Future<Map<String, dynamic>> iste(String yol, [Map<String, Object?> v = const {}]) async {
    final r = await _i.postUrl(Uri.parse('$sunucuAdresi/api/$yol'));
    r.headers
      ..contentType = ContentType.json
      ..set('Origin', sunucuAdresi)
      ..set('Sec-Fetch-Site', 'same-origin');
    final govde = utf8.encode(jsonEncode({...v, 'anahtar': ?anahtar}));
    r.contentLength = govde.length;
    r.add(govde);
    final y = await r.close();
    final g = jsonDecode(await utf8.decodeStream(y)) as Map<String, dynamic>;
    expect(y.statusCode, 200, reason: '$yol: $g');
    anahtar = g['anahtar'] as String? ?? anahtar;
    return g;
  }
}

void main() {
  if (!sunucuAdresi.startsWith('http://127.0.0.1')) {
    test('yerel sunucu verilmedi', () {}, skip: 'SUNUCU=http://127.0.0.1:<port> gerekli');
    return;
  }
  LiveTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  HttpOverrides.global = null;
  final kok = GlobalKey();

  Future<void> yaziTipi(String ad, List<String> d) async {
    final y = FontLoader(ad);
    for (final f in d) {
      y.addFont(File(f).readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await y.load();
  }

  Future<void> cek(String ad) async {
    final k = Platform.environment['EKRAN'];
    if (k == null) return;
    final r = (await (kok.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: double.parse(Platform.environment['ORAN'] ?? '2')));
    final b = await r.toByteData(format: ui.ImageByteFormat.png);
    File('$k/$ad.png').writeAsBytesSync(b!.buffer.asUint8List());
  }

  Future<void> bekle(WidgetTester t, Finder f, {int sn = 15}) async {
    for (var i = 0; i < sn * 5 && f.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(f, findsWidgets);
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> dokun(WidgetTester t, Finder f) async {
    await t.pump(const Duration(milliseconds: 500)); // yazı kutusunun kaydırması bitsin
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 350));
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('uygulamadaki öğrenci sitedekiyle eşleşir, çalışır, konuşur, tanışır, engeller', (t) async {
    final en = double.parse(Platform.environment['EN'] ?? '393'), boy = double.parse(Platform.environment['BOY'] ?? '852');
    await TestWidgetsFlutterBinding.instance.setSurfaceSize(Size(en, boy));
    t.platformDispatcher.textScaleFactorTestValue = double.parse(Platform.environment['YAZI'] ?? '1');
    await yaziTipi('Atkinson', ['assets/Atkinson-Regular.ttf', 'assets/Atkinson-Bold.ttf']);
    await yaziTipi('Zilla', ['assets/ZillaSlab-Bold.ttf']);
    for (final (ad, d) in [('Arial', 'arial.ttf'), ('Apple Color Emoji', 'seguiemj.ttf')]) {
      if (File('C:/Windows/Fonts/$d').existsSync()) await yaziTipi(ad, ['C:/Windows/Fonts/$d']);
    }
    final simge = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (simge.existsSync()) await yaziTipi('MaterialIcons', [simge.path]);

    SharedPreferences.setMockInitialValues({});
    final cihaz = SahteCihaz(), site = Site();
    final masa = Masa(Sunucu(), cihaz, await SharedPreferences.getInstance())..basla();
    await t.pumpWidget(RepaintBoundary(key: kok, child: Uygulama(masa)));
    await t.pump(const Duration(milliseconds: 500));
    await cek('1-rehber');
    for (var i = 0; i < 3; i++) {
      await dokun(t, find.text('Devam'));
    }
    await cek('2-kurallar');
    await dokun(t, find.text('Kabul ediyorum'));

    // Form: eksik bilgiyle gönderilemez
    await dokun(t, find.text('Masaya otur'));
    expect(find.text('Okulunu seç.'), findsOneWidget);
    await dokun(t, find.text('Okulunu seç'));
    await t.pump(const Duration(milliseconds: 600));
    await t.enterText(find.byType(TextField).last, 'odtu');
    await t.pump(const Duration(milliseconds: 500));
    await cek('3-okul');
    await dokun(t, find.byType(ListTile).first);
    await t.pump(const Duration(milliseconds: 600));
    final okul = masa.form.okul;
    expect(okul, contains('Orta Doğu'));
    expect(find.text('Okulunu seç.'), findsNothing, reason: 'okul seçilince uyarı kalkmalı');
    await t.enterText(find.byType(TextField).at(0), 'Fizik 1');
    await t.enterText(find.byType(TextField).at(1), '3. ünitenin soruları');
    await dokun(t, find.text('Kütüphanedeyim ve 18 yaşından büyüğüm.'));
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, 900));
    await t.pump(const Duration(milliseconds: 500));
    await cek('4-form');
    await dokun(t, find.text('Masaya otur'));
    await bekle(t, find.text('Karşına biri oturunca lamba yanacak'));
    expect(cihaz.ekranAcik, isTrue);
    await dokun(t, find.text('Sayacı başlat'));
    expect(cihaz.bildirim, isNotNull);
    await t.pump(const Duration(milliseconds: 500));
    await cek('5-bekleme');

    // Sitedeki öğrenci aynı okulu yazıp oturur
    final g = await site.iste('otur', {
      'okul': okul, 'ders': 'fizik 1', 'hedef': 'Vize konularını tekrar etmek', 'dakika': 25, 'tarz': 'sohbet', 'baska': false, 'onay': true, 'cihaz': 'ab' * 16,
    });
    expect(g['durum'], 'masada', reason: 'site kullanıcısı bekleyen uygulama kullanıcısıyla hemen eşleşmeli');
    await bekle(t, find.text('Erken mola öner'));
    expect(masa.es['rumuz'], (await site.iste('durum'))['rumuz']);
    expect((g['es'] as Map)['hedef'], '3. ünitenin soruları');
    expect(cihaz.titredi, 1);
    expect(masa.tekBitis, isNull);
    await site.iste('sinyal', {'ad': 'zor'});
    await bekle(t, find.text('Zorlanıyor ama masada'));
    await dokun(t, find.text('Az kaldı'));
    await t.pump(const Duration(milliseconds: 600));
    expect(((await site.iste('durum'))['es'] as Map)['sinyal'], 'az');
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, 900));
    await t.pump(const Duration(milliseconds: 1000));
    await cek('6-masa');

    // İki taraf da isteyince mola
    await site.iste('oy', {'ad': 'mola'});
    await bekle(t, find.text('Mola teklifini kabul et'));
    await dokun(t, find.text('Mola teklifini kabul et'));
    await bekle(t, find.text('Tanışmak isterim'));
    await site.iste('mesaj', {'metin': 'Selam, 4. soruyu çözebildin mi?'});
    await bekle(t, find.text('Selam, 4. soruyu çözebildin mi?'));
    await t.enterText(find.byType(TextField), 'numaram 0532 123 45 67');
    await dokun(t, find.byTooltip('Gönder'));
    await t.pump(const Duration(milliseconds: 600));
    expect(((await site.iste('durum'))['mesajlar'] as List), hasLength(1), reason: 'numara gitmemeli');
    await cek('7-numara-engeli');
    await t.enterText(find.byType(TextField), 'Evet, enerji korunumundan çıkıyor');
    await dokun(t, find.byTooltip('Gönder'));
    await bekle(t, find.text('Evet, enerji korunumundan çıkıyor'));
    await dokun(t, find.byTooltip('Çıkartmalar'));
    await dokun(t, find.textContaining('Helal olsun'));
    await t.pump(const Duration(milliseconds: 600));
    final mesajlar = (await site.iste('durum'))['mesajlar'] as List;
    expect(mesajlar, hasLength(3));
    expect((mesajlar.last as Map)['cikartma'], 'helal');
    await t.pump(const Duration(milliseconds: 600));
    await cek('8-mola');

    // Tanışma
    await dokun(t, find.text('Tanışmak isterim'));
    await bekle(t, find.text('Seni nasıl tanısın?'));
    await t.pump(const Duration(milliseconds: 500));
    expect((await site.iste('durum'))['tanisma'], isFalse, reason: 'tek taraflı istek karşıya sızmamalı');
    await dokun(t, find.byType(ChoiceChip).first);
    await t.pump(const Duration(milliseconds: 300));
    expect(masa.g['ipucum'], isNull, reason: 'öneri Kaydet demeden gitmemeli');
    await dokun(t, find.text('Kaydet'));
    await t.pump(const Duration(milliseconds: 600));
    expect(masa.g['ipucum'], isNotNull);
    await site.iste('oy', {'ad': 'tanis'});
    await site.iste('ipucu', {'metin': 'Kulaklığım boynumda'});
    await bekle(t, find.text('İkiniz de tanışmak istediniz!'));
    expect((await site.iste('durum'))['es_ipucu'], masa.g['ipucum']);
    await cek('9-bulusma');
    await dokun(t, find.text('Pencereyi kapat'));
    await t.pump(const Duration(milliseconds: 700));

    // Rahatsız olunca ayrıl ve engelle: aynı iki kişi yeniden eşleşmez
    await dokun(t, find.text('Şikâyet et ya da engelle'));
    await bekle(t, find.text('Ne oldu?'));
    await dokun(t, find.text('Şikâyet et ve engelle'));
    expect(find.text('Şikâyet nedenini seç.'), findsOneWidget);
    expect(masa.canli, isTrue, reason: 'neden seçmeden masadan kalkmamalı');
    await dokun(t, find.text('Hakaret ya da taciz'));
    await cek('10-sikayet');
    await dokun(t, find.text('Şikâyet et ve engelle'));
    await bekle(t, find.textContaining('Şikâyetin alındı'));
    await cek('11-alindi');
    await t.drag(find.byType(SnackBar), const Offset(0, 300));
    await t.pump(const Duration(milliseconds: 600));
    expect(masa.disarida, isTrue);
    expect((await site.iste('durum'))['evre'], 'ayrildi');
    await dokun(t, find.text('Masaya otur'));
    await bekle(t, find.text('Karşına biri oturunca lamba yanacak'));
    final y = await site.iste('otur', {
      'okul': okul, 'ders': 'fizik 1', 'hedef': '', 'dakika': 25, 'tarz': 'sohbet', 'baska': false, 'onay': true,
    });
    expect(y['durum'], 'bekliyor', reason: 'engellenen kişi yeniden karşısına gelmemeli');
    await site.iste('ayril');

    // Başka tarayıcı kimliğiyle ama aynı cihaz koduyla dönse de engel sürer
    final donen = Sunucu()..cihazKodu = 'yeni-kimlik';
    final d = await donen.iste('otur', {
      'okul': okul, 'ders': 'fizik 1', 'hedef': '', 'dakika': 25, 'tarz': 'sohbet', 'baska': false, 'onay': true, 'cihaz': 'ab' * 16,
    });
    expect(d['durum'], 'bekliyor', reason: 'kalıcı engel cihaz koduyla işlemeli');
    await donen.iste('ayril', {'anahtar': d['anahtar']});
    donen.kapat();

    // Engel, aynı ağdaki başka bir uygulama kullanıcısını etkilemez
    final baska = Sunucu()..cihazKodu = 'baska-telefon';
    final b = await baska.iste('otur', {
      'okul': okul, 'ders': 'kimya', 'hedef': '', 'dakika': 25, 'tarz': 'sohbet', 'baska': false, 'onay': true,
    });
    expect(b['durum'], 'masada', reason: 'aynı ağdaki başka biri engelli sayılmamalı');
    await bekle(t, find.text('Masadan kalk'));
    baska.kapat();
    await dokun(t, find.text('Masadan kalk'));
    await bekle(t, find.text('Masaya otur'));
    expect(t.takeException(), isNull);
    masa.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
