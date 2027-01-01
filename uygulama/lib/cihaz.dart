import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

/// Telefonun kendi özellikleri. Denemelerde yerine sahtesi konur.
abstract class Cihaz {
  Future<void> hazirla();
  /// Bildirim gösterilebiliyorsa doğru döner.
  Future<bool> bildirimIzniIste();

  /// Süre bitince telefon kilitliyken de haber verir. Yalnızca bu telefonda kurulur, sunucuya gitmez.
  Future<void> bildirimKur(DateTime an, String baslik, String metin);
  Future<void> bildirimSil();

  /// Android 14 ve sonrası izin verilmezse bildirimi dakikalarca geciktirebilir. iPhone'da hep doğru.
  Future<bool> tamZamanliMi();
  Future<void> tamZamanliIste();
  Future<void> ekraniAcikTut(bool acik);
  void titret();
}

class GercekCihaz implements Cihaz {
  final _bildirim = FlutterLocalNotificationsPlugin();
  static const _no = 1;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _bildirim.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Bildirim ya da ekran kilidi çalışmazsa masa yine de çalışmalı.
  Future<void> _dene(Future<void> Function() is_) async {
    try {
      await is_();
    } catch (_) {}
  }

  @override
  Future<void> hazirla() => _dene(() async {
    await _bildirim.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_bildirim'),
        // İzin açılışta değil, ilk kez masaya oturunca istenir
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  });

  @override
  Future<bool> bildirimIzniIste() async {
    try {
      final ios = _bildirim.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await (ios?.requestPermissions(alert: true, sound: true) ?? _android?.requestNotificationsPermission()) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> tamZamanliMi() async {
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> tamZamanliIste() => _dene(() async => _android?.requestExactAlarmsPermission());

  @override
  Future<void> bildirimKur(DateTime an, String baslik, String metin) => _dene(() async {
    await _bildirim.cancel(id: _no);
    final tam = await tamZamanliMi();
    if (!an.isAfter(DateTime.now())) return;
    await _bildirim.zonedSchedule(
      id: _no,
      title: baslik,
      body: metin,
      scheduledDate: tz.TZDateTime.from(an, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('sure', 'Süre bildirimleri', importance: Importance.high),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: tam ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  });

  @override
  Future<void> bildirimSil() => _dene(() => _bildirim.cancel(id: _no));

  @override
  Future<void> ekraniAcikTut(bool acik) => _dene(() => WakelockPlus.toggle(enable: acik));

  @override
  void titret() => HapticFeedback.mediumImpact();
}
