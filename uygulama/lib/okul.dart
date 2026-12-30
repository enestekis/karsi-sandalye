import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tema.dart';

/// Büyük/küçük harf ve Türkçe karakter farkını yok sayar (sunucudaki `sade` ile aynı).
String sade(String m) {
  const eslesme = {'ı': 'i', 'ç': 'c', 'ğ': 'g', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  final kucuk = m.replaceAll(RegExp('[İI]'), 'i').toLowerCase();
  return kucuk.split('').map((h) => eslesme[h] ?? h).join().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
}

class Okul {
  Okul(Map<String, dynamic> o)
    : ad = o['ad'] as String,
      etiket = (o['kisa'] ?? o['tur'] ?? '') as String,
      _ara = sade(o['ad'] as String),
      _kisa = sade(o['kisa'] as String? ?? '');
  final String ad, etiket, _ara, _kisa;

  int _puan(String q) => _kisa == q
      ? 0
      : _ara.startsWith(q) || _kisa.startsWith(q)
      ? 1
      : q.split(' ').every((s) => ' $_ara'.contains(' $s'))
      ? 2
      : _ara.contains(q)
      ? 3
      : 9;
}

List<Okul> okulBul(List<Okul> okullar, String metin) {
  final q = sade(metin);
  if (q.isEmpty) return okullar;
  return [
    for (var p = 0; p <= 3; p++) ...okullar.where((o) => o._puan(q) == p),
  ];
}

Future<List<Okul>> okullariOku() async => [
  for (final o in jsonDecode(await rootBundle.loadString('assets/universiteler.json')) as List) Okul(o as Map<String, dynamic>),
];

/// Tam ekran okul arama. Listede olmayan okul da yazılabilir.
class OkulSec extends StatefulWidget {
  const OkulSec({super.key});
  @override
  State<OkulSec> createState() => _OkulSecState();
}

class _OkulSecState extends State<OkulSec> {
  List<Okul> _okullar = const [];
  String _metin = '';

  @override
  void initState() {
    super.initState();
    okullariOku().then((l) {
      if (mounted) setState(() => _okullar = l);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bulunan = okulBul(_okullar, _metin);
    final yazilan = _metin.trim();
    final elle = yazilan.length >= 3 && !bulunan.any((o) => o.ad == yazilan);
    return Scaffold(
      backgroundColor: Renk.kagit,
      appBar: AppBar(backgroundColor: Renk.kagit, foregroundColor: Renk.murekkep, title: const Text('Okulunu seç')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 80,
              buildCounter: sayacsiz,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Adını ya da kısaltmasını yaz', prefixIcon: Icon(Icons.search)),
              onChanged: (m) => setState(() => _metin = m),
              onSubmitted: (_) {
                if (yazilan.isNotEmpty && bulunan.isNotEmpty) Navigator.pop(context, bulunan.first.ad);
              },
            ),
          ),
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: bulunan.length + (elle ? 1 : 0),
              itemBuilder: (context, i) => i < bulunan.length
                  ? ListTile(
                      title: Text(bulunan[i].ad),
                      subtitle: Text(bulunan[i].etiket),
                      onTap: () => Navigator.pop(context, bulunan[i].ad),
                    )
                  : ListTile(
                      leading: const Icon(Icons.edit),
                      title: Text('“$yazilan” ile devam et'),
                      onTap: () => Navigator.pop(context, yazilan),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
