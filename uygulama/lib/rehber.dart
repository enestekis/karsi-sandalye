import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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
                          if (son) const Maddeler(kurallar) else Text(rehber[_adim].$2),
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

void bilgiAc(BuildContext context, String baslik, List<String> satirlar, {bool tamami = false}) => showModalBottomSheet<void>(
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
            if (tamami)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Renk.murekkep, padding: EdgeInsets.zero),
                onPressed: () => launchUrl(Uri.parse('$sunucuAdresi/gizlilik'), mode: LaunchMode.externalApplication),
                child: const Text('Gizlilik sayfasının tamamı'),
              ),
          ],
        ),
      ),
    ),
  ),
);
