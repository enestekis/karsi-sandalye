import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karsi_sandalye/main.dart';
import 'package:karsi_sandalye/masa.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sahte.dart';

/// Düğmelerde ortasından bölünen kelimeler.
Set<String> bolunenler(WidgetTester t) {
  final sonuc = <String>{};
  final dugmeler = find.byWidgetPredicate((w) => w is ButtonStyleButton || w is SegmentedButton || w is RawChip);
  for (final e in find.descendant(of: dugmeler, matching: find.byType(RichText)).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final metin = p.text.toPlainText();
    for (final k in RegExp(r'\S+').allMatches(metin)) {
      final satirlar = p.getBoxesForSelection(TextSelection(baseOffset: k.start, extentOffset: k.end)).map((b) => b.top.round()).toSet();
      if (satirlar.length > 1) sonuc.add(k[0]!);
    }
  }
  return sonuc;
}

void main() {
  const ortak = {'okul': 'A', 'ders': 'Fizik', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false};
  Map<String, dynamic> masada(String evre, [Map<String, dynamic> oy = const {}]) => {
    ...ortak, 'durum': 'masada', 'evre': evre, 'kalan': 1500, 'hiz': 1, 'dakika': 25, 'sohbet': true, 'rumuz': 'Sakin Baykuş', 'tur': 1,
    'es': <String, dynamic>{'rumuz': 'Meraklı Kirpi', 'ders': 'Kimya', 'ekranda': true}, 'oy': {...oy}, 'mesajlar': <dynamic>[],
  };
  final ekranlar = <String, Map<String, dynamic>>{
    'giriş': {'durum': 'disarida'},
    'bekleme': {...ortak, 'durum': 'bekliyor', 'okulda': 0, 'bekledi': 90},
    'çalışma': masada('calisma'),
    'mola': masada('mola'),
    'mola, istekler gönderilmiş': masada('mola', {'tur': true, 'tanis': true}),
    'son': masada('ayrildi'),
  };

  setUpAll(() async {
    for (final (aile, dosyalar) in [
      ('Atkinson', ['Atkinson-Regular', 'Atkinson-Bold']),
      ('Zilla', ['ZillaSlab-Bold']),
    ]) {
      final y = FontLoader(aile);
      for (final d in dosyalar) {
        y.addFont(rootBundle.load('assets/$d.ttf'));
      }
      await y.load();
    }
  });

  for (final MapEntry(key: ad, value: yanit) in ekranlar.entries) {
    testWidgets('büyük yazıda düğme kelimeleri bölünmez: $ad', (t) async {
      final sorunlar = <String>[];
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      for (final en in [320.0, 360.0, 412.0]) {
        for (final buyutme in [1.0, 1.3, 1.5, 2.0]) {
          SharedPreferences.setMockInitialValues({'kurallar': true});
          t.view
            ..devicePixelRatio = 1
            ..physicalSize = Size(en, 800);
          t.platformDispatcher.textScaleFactorTestValue = buyutme;
          final s = SahteSunucu()..yanit = yanit;
          final m = Masa(s, SahteCihaz()..tamZamanli = false, await SharedPreferences.getInstance())..bildirimGecikir = true;
          await m.eylem('durum');
          await t.pumpWidget(Uygulama(m));
          await t.pump(const Duration(seconds: 2));
          final hata = t.takeException();
          final b = bolunenler(t);
          if (b.isNotEmpty || hata != null) sorunlar.add('${en.round()} genişlik, $buyutme kat: ${b.join(', ')} ${hata ?? ''}'.trim());
          await t.pumpWidget(const SizedBox());
          m.dispose();
        }
      }
      expect(sorunlar, isEmpty, reason: sorunlar.join('\n'));
    });
  }
}
