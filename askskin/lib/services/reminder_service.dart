import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/daily.dart';

/// 루틴별 알림 (매일 같은 시각 반복)
class ReminderService {
  ReminderService._();
  static final instance = ReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (_ready || !_supported) return;
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // 권한은 사용자가 알림을 켤 때 요청합니다
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// 알림 권한 요청. 허용되면 true.
  Future<bool> requestPermission() async {
    await init();
    if (!_ready) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  /// 루틴을 지웠을 때 예약된 알림 취소
  Future<void> cancel(int notifId) async {
    await init();
    if (!_ready) return;
    await _plugin.cancel(id: notifId);
  }

  /// 루틴의 알림 설정을 반영 (꺼져 있으면 취소, 켜져 있으면 매일 반복 예약)
  Future<void> apply(Routine routine) async {
    await init();
    if (!_ready) return;
    final r = routine.reminder;
    final stepCount = routine.steps.length;
    await _plugin.cancel(id: routine.notifId);
    if (!r.enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      r.hour,
      r.minute,
    );
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));

    await _plugin.zonedSchedule(
      id: routine.notifId,
      title: '⏰ ${routine.name} 시간이에요',
      body: stepCount > 0
          ? '오늘의 ${routine.name} $stepCount단계를 체크해 보세요.'
          : '${routine.name}을(를) 체크해 보세요.',
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'routine_reminder',
          '루틴 알림',
          channelDescription: '스킨케어 루틴 알림',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      // 정확한 알람 권한 없이 동작하도록 inexact 사용 (몇 분 정도 늦을 수 있음)
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
