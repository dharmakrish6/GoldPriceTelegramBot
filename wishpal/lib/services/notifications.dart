import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';

/// Schedules local notifications for upcoming occasions.
///
/// One "today" notification per day (all occasions grouped) plus an optional
/// advance reminder. Notifications are one-shot and fully rescheduled whenever
/// data changes or the app opens, which keeps us under iOS's 64-pending limit.
class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Payload of the notification that launched the app, if any.
  static String? launchPayload;

  /// Called when the user taps a notification while the app is running.
  static void Function(String payload)? onTap;

  static const _channel = AndroidNotificationDetails(
    'wishpal_reminders',
    'Birthday & occasion reminders',
    channelDescription: 'Reminds you to send wishes on birthdays, anniversaries and other occasions',
    importance: Importance.high,
    priority: Priority.high,
  );
  static const _details = NotificationDetails(
    android: _channel,
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('WishPal: timezone lookup failed, using UTC: $e');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null) onTap?.call(p);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      launchPayload = launch!.notificationResponse?.payload;
    }
    _ready = true;
  }

  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  static Future<void> showTest(AppStore store) async {
    if (!_ready) return;
    final today = occurrencesOn(store.occasions, DateTime.now());
    final body = today.isEmpty
        ? 'Notifications are working. You will be reminded at '
            '${store.settings.notifyHour.toString().padLeft(2, '0')}:${store.settings.notifyMinute.toString().padLeft(2, '0')}.'
        : _summary(store, today);
    await _plugin.show(id: 999999, title: '🎉 WishPal', body: body, notificationDetails: _details, payload: 'home');
  }

  static String _summary(AppStore store, List<Occurrence> list) => list.map((o) {
        final years = o.years != null && o.occasion.type != OccasionType.other ? ' (${ordinal(o.years!)})' : '';
        return '${o.occasion.type.emoji} ${store.labelFor(o.occasion)}$years';
      }).join('\n');

  static Future<void> reschedule(AppStore store) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    final s = store.settings;
    if (!s.notificationsOn || store.occasions.isEmpty) return;

    final now = tz.TZDateTime.now(tz.local);
    final limit = Platform.isIOS ? 60 : 300;
    final jobs = <(tz.TZDateTime, String, String, String)>[];

    for (var i = 0; i <= 366 && jobs.length < limit; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      final at = tz.TZDateTime(tz.local, day.year, day.month, day.day, s.notifyHour, s.notifyMinute);

      final todays = occurrencesOn(store.occasions, day);
      if (todays.isNotEmpty && at.isAfter(now)) {
        final title = todays.length == 1
            ? '${todays.first.occasion.type.emoji} Today: ${store.labelFor(todays.first.occasion)}'
            : '🎉 ${todays.length} occasions today';
        final payload = todays.length == 1 ? 'occ:${todays.first.occasion.id}' : 'home';
        jobs.add((at, title, '${_summary(store, todays)}\nTap to send wishes on WhatsApp 💬', payload));
      }

      if (s.remindDaysBefore > 0) {
        final ahead = DateTime(day.year, day.month, day.day + s.remindDaysBefore);
        final soon = occurrencesOn(store.occasions, ahead);
        if (soon.isNotEmpty && at.isAfter(now)) {
          final when = s.remindDaysBefore == 1 ? 'Tomorrow' : 'In ${s.remindDaysBefore} days';
          jobs.add((at.add(const Duration(minutes: 1)), '⏰ $when', '${_summary(store, soon)}\nPlan a gift or a call? 🎁', 'home'));
        }
      }
    }

    for (var i = 0; i < jobs.length && i < limit; i++) {
      final (at, title, body, payload) = jobs[i];
      try {
        await _plugin.zonedSchedule(
          id: i + 1,
          scheduledDate: at,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
          payload: payload,
        );
      } catch (e) {
        debugPrint('WishPal: could not schedule notification: $e');
        break;
      }
    }
  }
}
