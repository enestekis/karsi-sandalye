import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'masa.dart';
import 'metinler.dart';
import 'okul.dart';
import 'rehber.dart';
import 'sunucu.dart';
import 'tema.dart';

String saatYaz(int sn) => '${(sn ~/ 60).toString().padLeft(2, '0')}:${(sn % 60).toString().padLeft(2, '0')}';

class AnaEkran extends StatefulWidget {
  const AnaEkran(this.masa, {super.key});
  final Masa masa;
  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> with WidgetsBindingObserver {
  Masa get masa => widget.masa;
  final _kaydir = ScrollController();
  String _oncekiGorunum = '';
  bool _pencereAcik = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    masa.pencereAc.addListener(_pencere);
    masa.addListener(_degisti);
  }

  @override
  void dispose() {
    masa.removeListener(_degisti);
    masa.pencereAc.removeListener(_pencere);
    WidgetsBinding.instance.removeObserver(this);
    _kaydir.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) =>
      // Bildirim çekmecesi ya da izin penceresi açıkken (inactive) uygulama hâlâ görünür: sormayı kesme
      masa.oneGeldi(s == AppLifecycleState.resumed || s == AppLifecycleState.inactive);

  /// Ekran değişince başa dön; mola bitince açık kalmış buluşma penceresini kapat.
  void _degisti() {
    final gorunum = '${masa.durum} ${masa.evre}';
    if (gorunum == _oncekiGorunum) return;
    _oncekiGorunum = gorunum;
    if (_pencereAcik && !masa.mola) Navigator.pop(context);
    if (_kaydir.hasClients) _kaydir.jumpTo(0);
  }

  Future<void> _pencere() async {
    if (_pencereAcik || masa.sikayetAcik || !mounted) return;
    _pencereAcik = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Renk.kagit,
      builder: (_) => BulusmaPenceresi(masa),
    );
    _pencereAcik = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: masa,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: SizedBox(
                width: double.infinity,
                // Büyük yazıda ikisi yan yana sığmazsa rumuz alta iner
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text('Karşı Sandalye', style: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 21)),
                    if (masa.g['rumuz'] != null) Text('Rumuzun ${masa.g['rumuz']}', style: const TextStyle(color: Renk.kagit)),
                  ],
                ),
              ),
            ),
            if (masa.baglantiYok && !masa.disarida)
              Container(
                width: double.infinity,
                color: Renk.uyari,
                padding: const EdgeInsets.all(10),
                child: const Text('Bağlantı koptu. Yeniden deneniyor.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: _kaydir,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                child: Column(
                  children: [
                    if (masa.bildirimGecikir && !masa.izinNotuKapali && (masa.canli || masa.bekliyor)) BildirimIzni(masa),
                    MasaCercevesi(
                      karsiDolu: masa.canli,
                      benDolu: !masa.disarida,
                      child: masa.disarida
                          ? Giris(masa)
                          : masa.bekliyor
                          ? Bekleme(masa)
                          : masa.canli
                          ? Oturum(masa)
                          : Son(masa),
                    ),
                    const SizedBox(height: 8),
                    if (masa.bildirimGecikir && masa.izinNotuKapali && (masa.canli || masa.bekliyor))
                      TextButton(onPressed: masa.cihaz.tamZamanliIste, child: const Text('Süre bildirimi tam zamanında gelsin')),
                    if (masa.canli) ...[
                      TextButton(onPressed: () => masa.eylem('ayril'), child: const Text('Masadan kalk')),
                      TextButton(onPressed: () => rahatsizOldum(context, masa), child: const Text('Şikâyet et ya da engelle')),
                    ],
                    if (masa.disarida)
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(onPressed: () => gizlilikAc(context, masa), child: const Text('Bilgilerime ne oluyor?')),
                          TextButton(onPressed: () => bilgiAc(context, 'Masanın kuralları', kurallar, alt: const [GizlilikBaglantisi.cocuk()]), child: const Text('Kurallar')),
                          TextButton(onPressed: () => iletisimAc(context), child: const Text('Bize ulaş')),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Android 14 ve sonrası ayrı bir izin ister; ayarı açmadan önce neden gerektiği söylenir.
class BildirimIzni extends StatelessWidget {
  const BildirimIzni(this.masa, {super.key});
  final Masa masa;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Kagit(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Süre bitince haberin geç gelebilir', style: baslikYazisi.copyWith(fontSize: 19)),
          const SizedBox(height: 4),
          const Text('Telefonun pil harcamamak için bildirimi geciktirebilir. Açılan sayfada izin verirsen süre bittiği anda gelir.'),
          const SizedBox(height: 10),
          FilledButton(onPressed: masa.cihaz.tamZamanliIste, child: const Text('Ayarı aç')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Renk.murekkep),
            onPressed: masa.izinNotunuKapat,
            child: const Text('Şimdi değil'),
          ),
        ],
      ),
    ),
  );
}

/// Eşit genişlikte iki düğme. Büyük yazıda bir kelime sığmayacaksa alt alta dizilir, kelime ortadan bölünmez.
class IkiliDugme extends StatelessWidget {
  const IkiliDugme({super.key, required this.yazilar, required this.dugmeler});
  final List<String> yazilar;
  final List<Widget> dugmeler;
  static const _ara = 10.0;

  @override
  Widget build(BuildContext context) {
    final bicim = Theme.of(context).outlinedButtonTheme.style!;
    final pay = bicim.padding!.resolve(const {})!.horizontal;
    final yaziBicimi = bicim.textStyle!.resolve(const {});
    final olcek = MediaQuery.textScalerOf(context);
    final enUzun = yazilar.map((y) {
      final t = TextPainter(text: TextSpan(text: y, style: yaziBicimi), textDirection: TextDirection.ltr, textScaler: olcek)..layout();
      final en = t.minIntrinsicWidth; // en uzun kelimenin genişliği
      t.dispose();
      return en;
    }).reduce(max);
    return LayoutBuilder(
      builder: (context, sinir) => (sinir.maxWidth - _ara) / 2 >= enUzun.ceil() + pay
          ? Row(spacing: _ara, children: [for (final d in dugmeler) Expanded(child: d)])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: _ara, children: dugmeler),
    );
  }
}

/// Şikâyet ya da yalnızca engel; ikisi de masadan kaldırır.
Future<void> rahatsizOldum(BuildContext context, Masa masa) async {
  final mesajci = ScaffoldMessenger.of(context);
  masa.sikayetAcik = true;
  final sonuc = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Renk.kagit,
    builder: (_) => SikayetPenceresi(masa),
  );
  masa.sikayetAcik = false;
  if (sonuc != null) mesajci.showSnackBar(SnackBar(content: Text(sonuc), duration: const Duration(seconds: 8)));
}

class SikayetPenceresi extends StatefulWidget {
  const SikayetPenceresi(this.masa, {super.key});
  final Masa masa;
  @override
  State<SikayetPenceresi> createState() => _SikayetPenceresiState();
}

class _SikayetPenceresiState extends State<SikayetPenceresi> {
  final _aciklama = TextEditingController();
  String? _neden, _hata;
  bool _gidiyor = false;

  @override
  void dispose() {
    _aciklama.dispose();
    super.dispose();
  }

  Future<void> _gonder({required bool sikayet}) async {
    if (sikayet && _neden == null) return setState(() => _hata = 'Şikâyet nedenini seç.');
    setState(() {
      _gidiyor = true;
      _hata = null;
    });
    try {
      await (sikayet ? widget.masa.engelle(neden: _neden, aciklama: _aciklama.text) : widget.masa.engelle());
      if (!mounted) return;
      Navigator.pop(
        context,
        sikayet
            ? 'Şikâyetin alındı. Bu kişiyle bir daha eşleşmeyeceksin. Tehlikede olduğunu düşünüyorsan 112\'yi ara.'
            : 'Bu kişi engellendi. Bir daha eşleşmeyeceksiniz.',
      );
    } on SunucuHatasi catch (h) {
      if (mounted) {
        setState(() {
          _gidiyor = false;
          _hata = h.mesaj;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Kagit(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Semantics(header: true, child: Text('Ne oldu?', style: baslikYazisi.copyWith(fontSize: 24))),
            const Text('İkisinde de masadan kalkarsın ve bu kişiyle bir daha eşleşmezsin.'),
            RadioGroup<String>(
              groupValue: _neden,
              onChanged: (n) => setState(() {
                _neden = n;
                _hata = null;
              }),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    for (final MapEntry(:key, :value) in sikayetNedenleri.entries)
                      RadioListTile(value: key, title: Text(value), contentPadding: EdgeInsets.zero),
                  ],
                ),
              ),
            ),
            TextField(
              controller: _aciklama,
              maxLength: 200,
              buildCounter: sayacsiz,
              decoration: const InputDecoration(labelText: 'Eklemek istediğin', hintText: 'Boş bırakabilirsin'),
            ),
            const Text(
              'Karşındakinin bu masada son 10 dakikada yazdıkları şikâyete eklenir. Senin mesajların eklenmez.',
              style: TextStyle(color: Renk.soluk, fontSize: 15),
            ),
            if (_hata != null)
              Semantics(
                liveRegion: true,
                child: Text(_hata!, style: const TextStyle(color: Renk.uyari, fontWeight: FontWeight.w700)),
              ),
            FilledButton(onPressed: _gidiyor ? null : () => _gonder(sikayet: true), child: const Text('Şikâyet et ve engelle')),
            OutlinedButton(onPressed: _gidiyor ? null : () => _gonder(sikayet: false), child: const Text('Yalnızca engelle')),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Renk.murekkep),
              onPressed: () => Navigator.pop(context),
              child: const Text('Vazgeç'),
            ),
          ],
        ),
      ),
    ),
  );
}

class Giris extends StatefulWidget {
  const Giris(this.masa, {super.key});
  final Masa masa;
  @override
  State<Giris> createState() => _GirisState();
}

class _GirisState extends State<Giris> {
  Masa get masa => widget.masa;
  FormBilgisi get form => masa.form;
  late final _ders = TextEditingController(text: form.ders), _hedef = TextEditingController(text: form.hedef);
  String? _eksik;

  @override
  void dispose() {
    _ders.dispose();
    _hedef.dispose();
    super.dispose();
  }

  /// Formda bir şey değişince eski uyarı kalkar.
  void _degis(VoidCallback f) => setState(() {
    _eksik = null;
    f();
  });

  void _gonder() {
    FocusScope.of(context).unfocus();
    setState(
      () => _eksik = form.okul.isEmpty
          ? 'Okulunu seç.'
          : form.ders.trim().isEmpty
          ? 'Hangi derse çalıştığını yaz.'
          : !form.onay
          ? 'Devam etmek için kütüphanede ve 18 yaşından büyük olduğunu onayla.'
          : null,
    );
    if (_eksik == null) unawaited(masa.otur());
  }

  Widget _etiket(String m) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 4),
    child: Text(m, style: const TextStyle(fontWeight: FontWeight.w700)),
  );

  Widget _secenek<T extends Object>(Map<T, String> secenekler, T secili, ValueChanged<T> sec) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<T>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        selectedBackgroundColor: Renk.murekkep,
        selectedForegroundColor: Colors.white,
        foregroundColor: Renk.murekkep,
      ),
      segments: [for (final MapEntry(:key, :value) in secenekler.entries) ButtonSegment(value: key, label: Text(value))],
      selected: {secili},
      onSelectionChanged: (s) => _degis(() => sec(s.first)),
    ),
  );

  Widget _onay(bool deger, ValueChanged<bool> degis, Widget metin) => MergeSemantics(
    child: InkWell(
      onTap: () => _degis(() => degis(!deger)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(value: deger, onChanged: (d) => _degis(() => degis(d!))),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 11), child: metin)),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final hata = _eksik ?? masa.formHatasi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Karşındaki sandalye boş kalmasın.', style: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 32)),
        ),
        const SizedBox(height: 10),
        const Text(
          'Okulunda, şu an kütüphanede çalışan biriyle anonim olarak aynı masaya otur. Süreniz ortak, sohbet yalnızca molada.',
          style: TextStyle(color: Renk.kagit, fontSize: 16.5, height: 1.4),
        ),
        const SizedBox(height: 16),
        Kagit(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Okulun', style: TextStyle(fontWeight: FontWeight.w700)),
              InkWell(
                onTap: () async {
                  final ad = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const OkulSec(), fullscreenDialog: true));
                  if (ad != null && mounted) _degis(() => form.okul = ad);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.expand_more)),
                  child: Text(form.okul.isEmpty ? 'Okulunu seç' : form.okul, style: TextStyle(color: form.okul.isEmpty ? Renk.soluk : Renk.murekkep)),
                ),
              ),
              _etiket('Ders'),
              TextField(
                controller: _ders,
                maxLength: 40,
                buildCounter: sayacsiz,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: 'Örneğin Fizik 1'),
                onChanged: (m) => _degis(() => form.ders = m),
              ),
              _etiket('Bugünkü hedefin'),
              TextField(
                controller: _hedef,
                maxLength: 90,
                buildCounter: sayacsiz,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: '3. ünitenin sorularını bitirmek',
                  helperText: 'Boş bırakabilirsin. Karşındaki bunu görür.',
                  helperMaxLines: 2,
                  helperStyle: TextStyle(color: Renk.soluk, fontSize: 14),
                ),
                onChanged: (m) => form.hedef = m,
              ),
              _etiket('Ne kadar çalışacaksın?'),
              _secenek({25: '25 dk', 50: '50 dk', 90: '90 dk'}, form.dakika, (d) => form.dakika = d),
              _etiket('Molada'),
              _secenek({'sohbet': 'Sohbet olur', 'sessiz': 'Sessiz kalayım'}, form.tarz, (t) => form.tarz = t),
              const SizedBox(height: 12),
              _onay(
                form.baska,
                (d) => form.baska = d,
                const Text('Okulumda çalışan yoksa başka okuldan biriyle eşleştir (önerilen). Karşındaki okulunun adını görür.'),
              ),
              _onay(form.onay, (d) => form.onay = d, const Text('Kütüphanedeyim ve 18 yaşından büyüğüm.')),
              if (hata != null)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(hata, style: const TextStyle(color: Renk.uyari, fontWeight: FontWeight.w700)),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: masa.mesgul ? null : _gonder, child: Text(masa.mesgul ? 'Masa aranıyor' : 'Masaya otur')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Verilen ana kadar geri sayar. Yalnızca kendini yeniler.
class GeriSayim extends StatefulWidget {
  const GeriSayim(this.bitis, {super.key, required this.yazi, this.hiz = 1, this.bitince});
  final DateTime bitis;
  final TextStyle yazi;

  /// Sunucu denemede zamanı hızlandırabilir; gerçekte hep 1.
  final num hiz;
  final VoidCallback? bitince;
  @override
  State<GeriSayim> createState() => _GeriSayimState();
}

class _GeriSayimState extends State<GeriSayim> {
  late Timer _saat;
  int get _kalan => max(0, (widget.bitis.difference(DateTime.now()).inMilliseconds / 1000 * widget.hiz).ceil());

  @override
  void initState() {
    super.initState();
    _saat = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (_kalan == 0 && widget.bitince != null) {
        t.cancel();
        widget.bitince!();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _saat.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      saatYaz(_kalan),
      semanticsLabel: '${(_kalan / 60).ceil()} dakika kaldı',
      style: widget.yazi.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

class Bekleme extends StatefulWidget {
  const Bekleme(this.masa, {super.key});
  final Masa masa;
  @override
  State<Bekleme> createState() => _BeklemeState();
}

class _BeklemeState extends State<Bekleme> {
  @override
  Widget build(BuildContext context) {
    final masa = widget.masa, g = masa.g;
    final okulda = g['okulda'] as int? ?? 0, baska = g['baska'] == true;
    final tek = masa.tekBitis, isliyor = tek != null && tek.isAfter(DateTime.now());
    const beyaz = TextStyle(color: Renk.kagit, fontSize: 16.5, height: 1.4);
    Widget kutu(String baslik, List<Widget> icerik) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xff8d95e0)), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [Text(baslik, textAlign: TextAlign.center, style: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 19)), ...icerik]),
    );
    return Column(
      children: [
        Container(
          width: 96,
          height: 96,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Renk.yesil, shape: BoxShape.circle, border: Border.all(color: const Color(0xff0f5240), width: 8)),
          child: const Center(child: CircleAvatar(radius: 12, backgroundColor: Color(0xff7e9e63))),
        ),
        Semantics(
          header: true,
          child: Text('Karşına biri oturunca lamba yanacak', textAlign: TextAlign.center, style: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 25)),
        ),
        const SizedBox(height: 12),
        Text(
          '${okulda > 0 ? '${g['okul']}: şu an $okulda kişi eşleşmiş çalışıyor.' : '${g['okul']}: şu an başka çalışan yok. İlk oturan sensin.'}'
          '${baska ? ' Kimse gelmezse başka okullara da bakıyoruz.' : ''}',
          textAlign: TextAlign.center,
          style: beyaz,
        ),
        const SizedBox(height: 10),
        const Text(
          'Eşleşene kadar uygulama açık kalsın, ekranın kendiliğinden kapanmaz. Eşleştikten sonra telefonunu kilitleyebilirsin.',
          textAlign: TextAlign.center,
          style: beyaz,
        ),
        if (!baska && (g['bekledi'] as int? ?? 0) >= 60)
          kutu('Başka okullara da bakalım mı?', [
            const SizedBox(height: 6),
            const Text('Okulunda şu an boşta kimse yok. Eşleşirsen karşındaki okulunun adını görür.', textAlign: TextAlign.center, style: beyaz),
            const SizedBox(height: 10),
            FilledButton(onPressed: masa.baskaOkullaraBak, child: const Text('Evet, bak')),
          ]),
        kutu(isliyor ? 'Tek başına çalışıyorsun' : tek != null ? 'Süreyi tamamladın' : 'Beklerken başla', [
          if (isliyor)
            GeriSayim(
              tek,
              key: ValueKey(tek),
              yazi: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 52),
              bitince: () => setState(masa.cihaz.titret),
            ),
          const SizedBox(height: 6),
          Text(
            isliyor
                ? 'Biri gelince ortak süreniz baştan başlar.'
                : tek != null
                ? 'Biraz mola ver. Hazır olunca yeniden başlat.'
                : '${g['sure']} dakikalık sayaç senin için işlesin. Biri gelince ortak süreniz baştan başlar.',
            textAlign: TextAlign.center,
            style: beyaz,
          ),
          const SizedBox(height: 10),
          if (isliyor)
            TextButton(onPressed: () => masa.tekAyarla(null), child: const Text('Sayacı durdur'))
          else
            FilledButton(
              onPressed: () => masa.tekAyarla(DateTime.now().add(Duration(minutes: g['sure'] as int))),
              child: Text(tek != null ? 'Yeniden başlat' : 'Sayacı başlat'),
            ),
        ]),
        const SizedBox(height: 8),
        TextButton(onPressed: () => masa.eylem('ayril'), child: const Text('Vazgeç')),
      ],
    );
  }
}

class Oturum extends StatelessWidget {
  const Oturum(this.masa, {super.key});
  final Masa masa;

  @override
  Widget build(BuildContext context) {
    final g = masa.g, es = masa.es, mola = masa.mola;
    final hedef = es['hedef'] as String? ?? '';
    final durum = es['ekranda'] != true
        ? 'Ekranı kapalı, muhtemelen çalışıyor'
        : !mola && es['sinyal'] != null
        ? sinyaller[es['sinyal']]?.$2 ?? 'Masada'
        : 'Masada';
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: Kagit(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${es['rumuz']} ', style: baslikYazisi.copyWith(fontSize: 19)),
                      if (g['baska_okul'] == true) TextSpan(text: '${es['okul']} öğrencisi, '),
                      TextSpan(text: g['ortak_ders'] == true ? 'seninle aynı derse çalışıyor: ${es['ders']}' : '${es['ders']} çalışıyor'),
                    ],
                  ),
                ),
                Text(hedef.isEmpty ? 'Hedef yazmadı.' : 'Hedefi: $hedef', style: const TextStyle(color: Renk.soluk)),
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(durum, style: const TextStyle(color: Renk.yesil, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(
            children: [
              GeriSayim(masa.bitis!, hiz: g['hiz'] as num, yazi: baslikYazisi.copyWith(color: Renk.murekkep, fontSize: 84, height: 1)),
              Text(mola ? 'Mola' : '${g['dakika']} dakikalık çalışma', style: const TextStyle(color: Renk.murekkep, fontSize: 17)),
            ],
          ),
        ),
        SizedBox(width: double.infinity, child: Kagit(child: mola ? MolaAlani(masa) : _calisma(g))),
      ],
    );
  }

  Widget _calisma(Map<String, dynamic> g) {
    final hedefim = g['hedef'] as String? ?? '', oy = masa.oy;
    Widget isaret(String ad) {
      final secili = g['benim_sinyal'] == ad;
      return Semantics(
        selected: secili,
        child: OutlinedButton(
          style: secili ? OutlinedButton.styleFrom(backgroundColor: Renk.murekkep, foregroundColor: Colors.white) : null,
          onPressed: () => masa.eylem('sinyal', {'ad': ad}),
          child: Text(sinyaller[ad]!.$1, textAlign: TextAlign.center),
        ),
      );
    }

    // İki satır aynı ölçüye bakar; biri yan yana, öbürü alt alta kalmaz
    final yazilar = [for (final s in sinyaller.values) s.$1];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(hedefim.isEmpty ? '${g['ders']} çalışıyorsun. Karşındakine bir işaret bırakabilirsin.' : 'Hedefin: $hedefim'),
        IkiliDugme(yazilar: yazilar, dugmeler: [isaret('devam'), isaret('zor')]),
        IkiliDugme(yazilar: yazilar, dugmeler: [isaret('az'), isaret('bitti')]),
        FilledButton(
          onPressed: () => masa.eylem('oy', {'ad': 'mola'}),
          child: Text(
            oy['mola'] == true
                ? 'Mola isteğini geri al'
                : oy['es_mola'] == true
                ? 'Mola teklifini kabul et'
                : 'Erken mola öner',
          ),
        ),
      ],
    );
  }
}

String bulusmaMetni(Map<String, dynamic> g) =>
    'İkiniz de tanışmak istediniz. ${g['es_ipucu'] != null ? 'Karşındakinin ipucu: ${g['es_ipucu']}' : 'Karşındaki henüz ipucu yazmadı.'}';

class MolaAlani extends StatefulWidget {
  const MolaAlani(this.masa, {super.key});
  final Masa masa;
  @override
  State<MolaAlani> createState() => _MolaAlaniState();
}

class _MolaAlaniState extends State<MolaAlani> {
  Masa get masa => widget.masa;
  final _yazi = TextEditingController(), _liste = ScrollController();
  bool _panel = false;
  String? _hata;
  int _sayi = 0;

  @override
  void dispose() {
    _yazi.dispose();
    _liste.dispose();
    super.dispose();
  }

  Future<void> _gonder(Map<String, Object?> veri) async {
    try {
      await masa.iste('mesaj', veri);
      if (!mounted) return;
      setState(() {
        if (veri.containsKey('metin')) _yazi.clear();
        _panel = false;
        _hata = null;
      });
    } on SunucuHatasi catch (h) {
      if (mounted) setState(() => _hata = h.mesaj);
    }
  }

  void _metniGonder() {
    final m = _yazi.text.trim();
    if (m.isNotEmpty) unawaited(_gonder({'metin': m}));
  }

  Widget _mesaj(Map<String, dynamic> m) {
    final ben = m['ben'] == true, c = cikartmalar[m['cikartma']];
    return Align(
      alignment: ben ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        label: ben ? 'Sen' : 'Karşındaki',
        child: Container(
          constraints: const BoxConstraints(maxWidth: 270),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c != null
                ? Renk.isik
                : ben
                ? Renk.murekkep
                : Renk.balon,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            c != null ? '${c.$1} ${c.$2}' : m['metin'] as String,
            style: TextStyle(color: ben && c == null ? Colors.white : Renk.murekkep, fontWeight: c != null ? FontWeight.w700 : null),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = masa.g, oy = masa.oy, sohbet = g['sohbet'] == true;
    final mesajlar = (g['mesajlar'] as List).cast<Map<String, dynamic>>();
    if (mesajlar.length != _sayi) {
      _sayi = mesajlar.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_liste.hasClients) _liste.jumpTo(_liste.position.maxScrollExtent);
      });
    }
    final tanisabilir = !masa.tanisma && g['baska_okul'] != true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(sohbet ? 'Mola sohbeti açık. Kim olduğunu söylemek zorunda değilsin.' : 'Bu masa sessiz. Kalk, su iç, biraz yürü.'),
        if (sohbet) ...[
          if (mesajlar.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView(controller: _liste, shrinkWrap: true, children: [for (final m in mesajlar) _mesaj(m)]),
            ),
          Row(
            spacing: 4,
            children: [
              Expanded(
                child: TextField(
                  controller: _yazi,
                  maxLength: 300,
                  buildCounter: sayacsiz,
                  textInputAction: TextInputAction.send,
                  decoration: const InputDecoration(hintText: 'Mesaj yaz'),
                  onSubmitted: (_) => _metniGonder(),
                  onEditingComplete: () {}, // gönderince klavye açık kalsın
                ),
              ),
              IconButton(tooltip: 'Çıkartmalar', isSelected: _panel, onPressed: () => setState(() => _panel = !_panel), icon: const Icon(Icons.emoji_emotions_outlined)),
              IconButton.filled(tooltip: 'Gönder', onPressed: _metniGonder, icon: const Icon(Icons.send)),
            ],
          ),
          if (_panel)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final MapEntry(:key, :value) in cikartmalar.entries)
                  ActionChip(
                    backgroundColor: Renk.isik,
                    label: Text('${value.$1} ${value.$2}'),
                    onPressed: () => _gonder({'cikartma': key}),
                  ),
              ],
            ),
          if (_hata != null)
            Semantics(
              liveRegion: true,
              child: Text(_hata!, style: const TextStyle(color: Renk.uyari, fontWeight: FontWeight.w700)),
            ),
        ],
        FilledButton(
          onPressed: () => masa.eylem('oy', {'ad': 'tur'}),
          child: Text(
            oy['tur'] == true
                ? 'Karşındaki bekleniyor, geri al'
                : oy['es_tur'] == true
                ? 'Bir tur daha: o hazır'
                : 'Bir tur daha çalış',
          ),
        ),
        if (tanisabilir) ...[
          OutlinedButton(
            onPressed: () => masa.eylem('oy', {'ad': 'tanis'}),
            child: Text(oy['tanis'] == true ? 'Tanışma isteğini geri al' : 'Tanışmak isterim'),
          ),
          const Text('Tanışma isteğini karşındaki yalnızca o da isterse öğrenir.', style: TextStyle(color: Renk.soluk, fontSize: 15)),
        ],
        if (masa.tanisma) Text(bulusmaMetni(g), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (masa.tanisma || oy['tanis'] == true)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Renk.murekkep),
            onPressed: () => masa.pencereAc.value++,
            child: Text(
              masa.tanisma
                  ? 'Buluşma penceresini aç'
                  : g['ipucum'] != null
                  ? 'İpucun: ${g['ipucum']} (değiştir)'
                  : 'İpucunu yaz',
            ),
          ),
      ],
    );
  }
}

class BulusmaPenceresi extends StatefulWidget {
  const BulusmaPenceresi(this.masa, {super.key});
  final Masa masa;
  @override
  State<BulusmaPenceresi> createState() => _BulusmaPenceresiState();
}

class _BulusmaPenceresiState extends State<BulusmaPenceresi> {
  Masa get masa => widget.masa;
  late final _ipucu = TextEditingController(text: masa.g['ipucum'] as String? ?? '');
  final _oneriler = ([...ipucuOnerileri]..shuffle()).take(4).toList();
  String? _hata;

  @override
  void dispose() {
    _ipucu.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    try {
      await masa.iste('ipucu', {'metin': _ipucu.text});
      if (!mounted) return;
      setState(() => _hata = null);
      FocusScope.of(context).unfocus();
    } on SunucuHatasi catch (h) {
      if (mounted) setState(() => _hata = h.mesaj);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([masa, _ipucu]),
    builder: (context, _) {
      final g = masa.g, kayitli = g['ipucum'] as String?, metin = _ipucu.text.trim();
      final bilgi =
          _hata ??
          (metin.isNotEmpty && metin != kayitli
              ? 'Henüz gönderilmedi. Göndermek için Kaydet’e dokun.'
              : kayitli == null
              ? 'Telefon numarası ve kullanıcı adı yazılamaz.'
              : masa.tanisma
              ? 'İpucun gönderildi, karşındakine gösteriliyor.'
              : 'İpucun hazır. Karşındaki yalnızca o da tanışmak isterse görecek.');
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Kagit(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(masa.tanisma ? 'İkiniz de tanışmak istediniz!' : 'Seni nasıl tanısın?', style: baslikYazisi.copyWith(fontSize: 24)),
                Text(
                  masa.tanisma
                      ? 'Karşındakini şöyle tanıyacaksın:'
                      : 'Üzerinde ya da elinde kolay görünen bir şey yaz. Karşındaki bunu yalnızca o da tanışmak isterse görür.',
                ),
                if (masa.tanisma)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Renk.isik, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      g['es_ipucu'] as String? ?? 'Henüz ipucu yazmadı. Yazınca burada çıkacak.',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                TextField(
                  controller: _ipucu,
                  maxLength: 120,
                  buildCounter: sayacsiz,
                  decoration: const InputDecoration(labelText: 'Senin ipucun'),
                  onChanged: (_) => _hata = null,
                  onSubmitted: (_) => _kaydet(),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final o in _oneriler)
                      ChoiceChip(
                        label: Text(o),
                        selected: o == metin,
                        onSelected: (_) {
                          _hata = null;
                          _ipucu.text = o; // göndermek için Kaydet gerekir
                        },
                      ),
                  ],
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(bilgi, style: TextStyle(color: _hata != null ? Renk.uyari : Renk.soluk, fontSize: 15)),
                ),
                FilledButton(onPressed: metin.isEmpty ? null : _kaydet, child: const Text('Kaydet')),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Renk.murekkep),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Pencereyi kapat'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class Son extends StatelessWidget {
  const Son(this.masa, {super.key});
  final Masa masa;

  @override
  Widget build(BuildContext context) {
    final tur = masa.g['tur'] as int? ?? 0;
    const beyaz = TextStyle(color: Renk.kagit, fontSize: 17, height: 1.4);
    return SizedBox(
      width: double.infinity,
      child: Column(
        spacing: 12,
        children: [
          const SizedBox(height: 8),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              masa.evre == 'ayrildi' ? 'Karşındaki masadan kalktı' : 'Mola bitti, masa boşaldı',
              textAlign: TextAlign.center,
              style: baslikYazisi.copyWith(color: Renk.kagit, fontSize: 26),
            ),
          ),
          Text(
            tur > 0 ? 'Birlikte $tur tur çalıştınız.' : 'Aynı ders ve hedefle yeni birini bekleyebilirsin.',
            textAlign: TextAlign.center,
            style: beyaz,
          ),
          if (masa.tanisma) Text(bulusmaMetni(masa.g), textAlign: TextAlign.center, style: beyaz),
          FilledButton(onPressed: masa.mesgul ? null : masa.otur, child: const Text('Yeni birini bekle')),
          TextButton(onPressed: () => masa.eylem('ayril'), child: const Text('Başa dön')),
          TextButton(onPressed: () => rahatsizOldum(context, masa), child: const Text('Şikâyet et ya da engelle')),
        ],
      ),
    );
  }
}
