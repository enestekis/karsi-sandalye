import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cihaz.dart';
import 'ekranlar.dart';
import 'masa.dart';
import 'rehber.dart';
import 'sunucu.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final cihaz = GercekCihaz();
  await cihaz.hazirla();
  final masa = Masa(Sunucu(), cihaz, await SharedPreferences.getInstance())..basla();
  runApp(Uygulama(masa));
}

class Uygulama extends StatelessWidget {
  const Uygulama(this.masa, {super.key});
  final Masa masa;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Karşı Sandalye',
    debugShowCheckedModeBanner: false,
    theme: tema(),
    // Koyu zeminde saat ve pil açık renk görünsün
    builder: (context, ekran) => AnnotatedRegion(value: SystemUiOverlayStyle.light, child: ekran!),
    home: ListenableBuilder(
      listenable: masa,
      builder: (context, _) => masa.kurallarTamam ? AnaEkran(masa) : IlkAcilis(onKabul: masa.kurallariKabulEt),
    ),
  );
}
