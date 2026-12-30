import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

/// Telefonun kendi özellikleri. Denemelerde yerine sahtesi konur.
abstract class Cihaz {
  Future<void> hazirla();
  Future<void> bildirimIzniIste();

  /// Süre bitince telefon kilitliyken de haber verir. Yalnızca bu telefonda kurulur, sunucuya gitmez.
  Future<void> bildirimKur(DateTime an, String baslik, String metin);
  Future<void> bildirimSil();
  Future<void> ekraniAcikTut(bool acik);
  void titret();
}

class GercekCihaz implements Cihaz {
  final _bildirim = FlutterLocalNotificationsPlugin();
  static const _no = 1;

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
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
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
  Future<void> bildirimIzniIste() => _dene(() async {
    await _bildirim
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
    await _bildirim
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  });

  @override
  Future<void> bildirimKur(DateTime an, String baslik, String metin) => _dene(() async {
    await _bildirim.cancel(id: _no);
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
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  });

  @override
  Future<void> bildirimSil() => _dene(() => _bildirim.cancel(id: _no));

  @override
  Future<void> ekraniAcikTut(bool acik) => _dene(() => WakelockPlus.toggle(enable: acik));

  @override
  void titret() => HapticFeedback.mediumImpact();
}
