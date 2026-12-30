import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'masa.dart';
import 'metinler.dart';
import 'sunucu.dart';
import 'tema.dart';

/// İlk açılış: üç adımlık tanıtım, sonra kabul edilmesi gereken kurallar.
class IlkAcilis extends StatefulWidget {
  const IlkAcilis({super.key, required this.onKabul});
  final VoidCallback onKabul;
  @override
  State<IlkAcilis> createState() => _IlkAcilisState();
}

class _IlkAcilisState extends State<IlkAcilis> {
  int _adim = 0;

  @override
  Widget build(BuildContext context) {
    final son = _adim == rehber.length;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Kagit(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(son ? 'Masanın kuralları' : rehber[_adim].$1, style: baslikYazisi.copyWith(fontSize: 28)),
                          ),
                          const SizedBox(height: 12),
                          if (son) ...const [
                            Text('“Kabul ediyorum”a basınca bu kuralları ve bilgilerinin gizlilik sayfasında anlatıldığı gibi kullanılmasını kabul edersin.'),
                            SizedBox(height: 12),
                            Maddeler(kurallar),
                          ] else
                            Text(rehber[_adim].$2),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    if (son) const GizlilikBaglantisi(renk: Renk.kagit),
                    if (_adim > 0) TextButton(onPressed: () => setState(() => _adim--), child: const Text('Geri')),
                    Text('${_adim + 1} / ${rehber.length + 1}', style: const TextStyle(color: Renk.kagit)),
                    FilledButton(
                      onPressed: son ? widget.onKabul : () => setState(() => _adim++),
                      child: Text(son ? 'Kabul ediyorum' : 'Devam'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Maddeler extends StatelessWidget {
  const Maddeler(this.satirlar, {super.key});
  final List<String> satirlar;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final s in satirlar)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(child: Text(s)),
            ],
          ),
        ),
    ],
  );
}

/// Tarayıcı ya da posta uygulaması açılamazsa uygulama yine de çalışmalı.
Future<void> disaridaAc(Uri adres) async {
  try {
    await launchUrl(adres, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

final _baglanti = TextButton.styleFrom(foregroundColor: Renk.murekkep, padding: EdgeInsets.zero);

class GizlilikBaglantisi extends StatelessWidget {
  const GizlilikBaglantisi({super.key, this.renk = Renk.murekkep}) : _yol = 'gizlilik', _yazi = 'Gizlilik sayfasını aç';
  const GizlilikBaglantisi.cocuk({super.key}) : renk = Renk.murekkep, _yol = 'cocuk-guvenligi', _yazi = 'Çocuk güvenliği sayfasını aç';
  final String _yol, _yazi;
  final Color renk;
  @override
  Widget build(BuildContext context) => TextButton(
    style: _baglanti.copyWith(foregroundColor: WidgetStatePropertyAll(renk)),
    onPressed: () => disaridaAc(Uri.parse('$sunucuAdresi/$_yol')),
    child: Text(_yazi),
  );
}

void gizlilikAc(BuildContext context, Masa masa) => bilgiAc(context, 'Bilgilerime ne oluyor?', gizlilik, alt: [
  const GizlilikBaglantisi(),
  TextButton(
    style: _baglanti.copyWith(foregroundColor: const WidgetStatePropertyAll(Renk.uyari)),
    onPressed: () => _silmeyiSor(context, masa),
    child: const Text('Onayımı geri çek ve bilgilerimi sil'),
  ),
]);

Future<void> _silmeyiSor(BuildContext context, Masa masa) async {
  final gezgin = Navigator.of(context);
  final evet = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Bu telefondaki bilgiler silinsin mi?'),
      content: const SingleChildScrollView(child: Text(silmeUyarisi)),
      actions: [
        TextButton(style: _baglanti, onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Renk.uyari),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sil'),
        ),
      ],
    ),
  );
  if (evet != true) return;
  gezgin.pop();
  await masa.bilgileriSil();
}

void iletisimAc(BuildContext context) => bilgiAc(context, 'Bize ulaş', iletisim, alt: [
  const SelectableText(destekAdresi, style: TextStyle(fontWeight: FontWeight.w700)),
  TextButton(
    style: _baglanti,
    onPressed: () => disaridaAc(Uri(scheme: 'mailto', path: destekAdresi)),
    child: const Text('E-posta yaz'),
  ),
]);

void bilgiAc(BuildContext context, String baslik, List<String> satirlar, {List<Widget> alt = const []}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Renk.kagit,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      child: Kagit(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(baslik, style: baslikYazisi.copyWith(fontSize: 24)),
            const SizedBox(height: 12),
            Maddeler(satirlar),
            ...alt,
          ],
        ),
      ),
    ),
  ),
);
