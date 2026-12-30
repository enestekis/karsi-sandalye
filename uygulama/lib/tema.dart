import 'package:flutter/material.dart';

abstract final class Renk {
  static const zemin = Color(0xff262b61);
  static const masa = Color(0xff3a4190);
  static const kenar = Color(0xff1b1f4a);
  static const isik = Color(0xffffd66b);
  static const kagit = Color(0xfff5f7ff);
  static const murekkep = Color(0xff1a1d45);
  static const soluk = Color(0xff50557f);
  static const yesil = Color(0xff16765a);
  static const uyari = Color(0xffb3263c);
  static const balon = Color(0xffdfe3fb);
}

/// Atkinson'da “İ” harfi yok; iPhone'da Arial, Android'de Roboto tamamlar.
const _yedek = ['Arial', 'Apple Color Emoji'];

const baslikYazisi = TextStyle(fontFamily: 'Zilla', fontFamilyFallback: _yedek, fontWeight: FontWeight.w700, height: 1.15);

ThemeData tema() => ThemeData(
  fontFamily: 'Atkinson',
  fontFamilyFallback: _yedek,
  scaffoldBackgroundColor: Renk.zemin,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Renk.yesil,
    primary: Renk.yesil,
    onPrimary: Colors.white,
    surface: Renk.kagit,
    onSurface: Renk.murekkep,
    error: Renk.uyari,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 50),
      textStyle: const TextStyle(fontFamily: 'Atkinson', fontFamilyFallback: _yedek, fontSize: 17, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 50),
      foregroundColor: Renk.murekkep,
      side: const BorderSide(color: Renk.murekkep, width: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: const TextStyle(fontFamily: 'Atkinson', fontFamilyFallback: _yedek, fontSize: 16, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: Renk.kagit,
      textStyle: const TextStyle(
        fontFamily: 'Atkinson',
        fontFamilyFallback: _yedek,
        fontSize: 16,
        decoration: TextDecoration.underline,
      ),
    ),
  ),
  dialogTheme: const DialogThemeData(backgroundColor: Renk.kagit),
  inputDecorationTheme: const InputDecorationTheme(
    hintStyle: TextStyle(color: Renk.soluk),
    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Renk.murekkep, width: 1.5)),
    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Renk.yesil, width: 2.5)),
  ),
);

/// Masanın üstündeki açık renkli kâğıt.
class Kagit extends StatelessWidget {
  const Kagit({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: Renk.kagit, borderRadius: BorderRadius.circular(6)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: DefaultTextStyle.merge(style: const TextStyle(color: Renk.murekkep, fontSize: 16.5, height: 1.4), child: child),
    ),
  );
}

/// Üstte ve altta birer sandalye, ortada masa. Eşleşince lamba yanar.
class MasaCercevesi extends StatelessWidget {
  const MasaCercevesi({super.key, required this.karsiDolu, required this.benDolu, required this.child});
  final bool karsiDolu, benDolu;
  final Widget child;

  Widget _sandalye(bool dolu, bool ust) => AnimatedContainer(
    duration: const Duration(milliseconds: 500),
    width: 116,
    height: 18,
    decoration: BoxDecoration(
      color: dolu ? Renk.yesil : Renk.masa,
      border: Border.all(color: Renk.kenar, width: 2),
      borderRadius: ust ? const BorderRadius.vertical(top: Radius.circular(14)) : const BorderRadius.vertical(bottom: Radius.circular(14)),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _sandalye(karsiDolu, true),
      AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1200),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Renk.kenar, width: 2.5),
          gradient: RadialGradient(
            radius: .95,
            colors: karsiDolu ? const [Renk.isik, Renk.isik, Renk.masa] : const [Renk.masa, Renk.masa, Renk.masa],
            stops: const [0, .55, 1],
          ),
        ),
        child: child,
      ),
      _sandalye(benDolu, false),
    ],
  );
}

/// Yazı kutularının altında harf sayacı göstermez; sınır yine işler.
Widget? sayacsiz(BuildContext _, {required int currentLength, required bool isFocused, required int? maxLength}) => null;
