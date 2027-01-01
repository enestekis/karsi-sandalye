import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karsi_sandalye/main.dart';
import 'package:karsi_sandalye/masa.dart';
import 'package:karsi_sandalye/okul.dart';
import 'package:karsi_sandalye/sunucu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sahte.dart';

void main() {
  final okullar = [
    for (final o in jsonDecode(File('assets/universiteler.json').readAsStringSync()) as List) Okul(o as Map<String, dynamic>),
  ];

  test('okul arama Türkçe harf, kısaltma ve boşluk farkına takılmaz', () {
    expect(okulBul(okullar, 'ODTÜ').first.ad, contains('Orta Doğu'));
    expect(okulBul(okullar, 'odtu').first.ad, contains('Orta Doğu'));
    expect(okulBul(okullar, 'istanbul teknik').first.ad, contains('İstanbul Teknik'));
    expect(okulBul(okullar, 'ISTANBUL TEKNIK').first.ad, contains('İstanbul Teknik'));
    expect(okulBul(okullar, ''), hasLength(okullar.length));
    expect(okulBul(okullar, 'olmayan okul adı'), isEmpty);
  });

  test('eşleşince bildirim çalışma sonuna, molada mola sonuna kurulur; kalkınca silinir', () async {
    SharedPreferences.setMockInitialValues({});
    final cihaz = SahteCihaz();
    final s = SahteSunucu();
    final m = Masa(s, cihaz, await SharedPreferences.getInstance());
    Map<String, dynamic> masa(String evre, num kalan) => {
      'durum': 'masada', 'evre': evre, 'kalan': kalan, 'hiz': 1, 'dakika': 25, 'sohbet': true, 'es': <String, dynamic>{},
      'okul': 'A', 'ders': 'B', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false, 'oy': <String, dynamic>{}, 'mesajlar': <dynamic>[],
    };
    s.yanit = {'anahtar': 'x', 'durum': 'bekliyor', 'okul': 'A', 'ders': 'B', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false};
    await m.otur();
    expect(cihaz.ekranAcik, isTrue);
    expect(cihaz.bildirim, isNull);
    s.yanit = masa('calisma', 1500);
    await m.eylem('durum');
    expect(cihaz.titredi, 1);
    expect(cihaz.ekranAcik, isFalse);
    expect(cihaz.bildirim!.$2, 'Mola zamanı');
    expect(cihaz.bildirim!.$1.difference(DateTime.now()).inSeconds, closeTo(1500, 2));
    s.yanit = masa('calisma', 1499.4);
    await m.eylem('durum');
    expect(cihaz.kurulan, 1, reason: 'her eşitlemede yeniden kurulmamalı');
    s.yanit = masa('mola', 300);
    await m.eylem('durum');
    expect(cihaz.bildirim!.$2, 'Mola bitti');
    s.yanit = {'durum': 'disarida'};
    await m.eylem('ayril');
    expect(cihaz.bildirim, isNull);
    m.dispose();
  });

  test('tam zamanlı bildirim izni verilince kurulu bildirim yeniden kurulur', () async {
    SharedPreferences.setMockInitialValues({});
    final cihaz = SahteCihaz()..tamZamanli = false;
    final s = SahteSunucu();
    final m = Masa(s, cihaz, await SharedPreferences.getInstance())..basla();
    s.yanit = {'anahtar': 'x', 'durum': 'bekliyor', 'okul': 'A', 'ders': 'B', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false};
    await m.otur();
    m.tekAyarla(DateTime.now().add(const Duration(minutes: 25)));
    expect((m.bildirimGecikir, cihaz.kurulan), (true, 1));
    await cihaz.tamZamanliIste();
    m.oneGeldi(true);
    await Future<void>.delayed(Duration.zero);
    expect((m.bildirimGecikir, cihaz.kurulan), (false, 2));
    m.dispose();
  });

  testWidgets('bildirim gecikecekse nedeni söylenir, kapatılınca küçülür, izin verilince kalkar', (t) async {
    SharedPreferences.setMockInitialValues({'kurallar': true});
    final cihaz = SahteCihaz()..tamZamanli = false;
    final s = SahteSunucu();
    final m = Masa(s, cihaz, await SharedPreferences.getInstance())..basla();
    await t.pumpWidget(Uygulama(m));
    await t.pump();
    expect(find.text('Ayarı aç'), findsNothing, reason: 'masaya oturmadan sorulmaz');
    s.yanit = {'durum': 'bekliyor', 'okul': 'A', 'ders': 'B', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false};
    await m.otur();
    await t.pump();
    expect(find.text('Ayarı aç'), findsOneWidget);
    await t.tap(find.text('Şimdi değil'));
    await t.pump();
    expect(find.text('Ayarı aç'), findsNothing);
    await t.ensureVisible(find.text('Süre bildirimi tam zamanında gelsin'));
    await t.pump();
    await t.tap(find.text('Süre bildirimi tam zamanında gelsin'));
    expect(cihaz.tamZamanli, isTrue);
    m.oneGeldi(true);
    await t.pump();
    await t.pump();
    expect(find.text('Süre bildirimi tam zamanında gelsin'), findsNothing);
    await t.pumpWidget(const SizedBox());
    m.dispose();
  });

  test('engel telefonda kalır, sonraki oturuşta gönderilir ve 100 kişiyle sınırlıdır', () async {
    SharedPreferences.setMockInitialValues({'engeller': [for (var i = 0; i < 100; i++) 'eski$i']});
    final depo = await SharedPreferences.getInstance();
    final s = SahteSunucu(), m = Masa(s, SahteCihaz(), depo);
    s.yanit = {'durum': 'disarida', 'engel': '0123456789abcdef'};
    await m.engelle(neden: 'hakaret', aciklama: 'x');
    expect(s.son, containsPair('bildir', true));
    expect(s.son, containsPair('neden', 'hakaret'));
    s.yanit = {'durum': 'disarida'};
    await m.otur();
    final l = s.son['engeller']! as List;
    expect((l.length, l.first, l.last), (100, 'eski1', '0123456789abcdef'));
    expect(s.son['cihaz'], matches(r'^[0-9a-f]{32}$'));
    expect(kaliciKod(depo), s.son['cihaz'], reason: 'kod her oturuşta aynı kalmalı');
    m.dispose();
  });

  test('onay geri çekilince telefonda bilgi kalmaz, yeni kod üretilir', () async {
    SharedPreferences.setMockInitialValues({'kurallar': true, 'anahtar': 'x', 'engeller': ['a'], 'tek': 1, 'cihaz': 'ab' * 16});
    final depo = await SharedPreferences.getInstance();
    final m = Masa(SahteSunucu(), SahteCihaz(), depo)..form.ders = 'Fizik';
    expect(m.kurallarTamam, isTrue);
    await m.bilgileriSil();
    expect((m.kurallarTamam, m.form.ders), (false, ''));
    expect(depo.getKeys(), {'gunluk-kod'});
    expect(kaliciKod(depo), isNot('ab' * 16));
    m.dispose();
  });

  testWidgets('kurallar ekranında gizlilik bağlantısı, ana ekranda iletişim ve silme var', (t) async {
    SharedPreferences.setMockInitialValues({});
    final m = Masa(SahteSunucu(), SahteCihaz(), await SharedPreferences.getInstance());
    await t.pumpWidget(Uygulama(m));
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Devam'));
      await t.pumpAndSettle();
    }
    expect(find.text('Gizlilik sayfasını aç'), findsOneWidget);
    await t.tap(find.text('Kabul ediyorum'));
    await t.pumpAndSettle();
    Future<void> bas(String yazi) async {
      await t.ensureVisible(find.text(yazi));
      await t.pumpAndSettle();
      await t.tap(find.text(yazi));
      await t.pumpAndSettle();
    }

    await bas('Bize ulaş');
    expect(find.text('karsisandalye@gmail.com'), findsOneWidget);
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    await bas('Bilgilerime ne oluyor?');
    await bas('Onayımı geri çek ve bilgilerimi sil');
    await bas('Vazgeç');
    expect(m.kurallarTamam, isTrue);
    await bas('Onayımı geri çek ve bilgilerimi sil');
    await bas('Sil');
    expect(find.text('Masana otur'), findsOneWidget);
    m.dispose();
  });

  test('cihaz kodu gün içinde aynı kalır, ertesi gün değişir', () async {
    SharedPreferences.setMockInitialValues({});
    final depo = await SharedPreferences.getInstance();
    final a = gunlukKod(depo, DateTime(2027, 1, 5, 9));
    expect(gunlukKod(depo, DateTime(2027, 1, 5, 23)), a);
    expect(gunlukKod(depo, DateTime(2027, 1, 6)), isNot(a));
  });

  test('sunucu anahtarı tanımazsa uygulama forma döner, bağlantı koparsa masada kalır', () async {
    SharedPreferences.setMockInitialValues({'anahtar': 'eski'});
    final depo = await SharedPreferences.getInstance();
    final s = SahteSunucu();
    final m = Masa(s, SahteCihaz(), depo);
    s.yanit = {'anahtar': 'x', 'durum': 'bekliyor', 'okul': 'A', 'ders': 'B', 'hedef': '', 'sure': 25, 'tarz': 'sohbet', 'baska': false};
    await m.otur();
    s.hata = const SunucuHatasi('yok');
    await m.eylem('durum');
    expect(m.bekliyor && m.baglantiYok, isTrue);
    s.hata = const SunucuHatasi('Masan kapanmış.', 401);
    await m.eylem('durum');
    expect(m.disarida, isTrue);
    expect(m.formHatasi, 'Masan kapanmış.');
    expect(depo.getString('anahtar'), isNull);
    m.dispose();
  });
}
