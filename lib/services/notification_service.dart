import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;
import '../db/database_helper.dart';
import '../models/alarm_payload.dart';
import '../models/medication.dart';
import '../models/appointment.dart';
import '../screens/alarm_screen.dart';

class NotificationService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _audioChannel = MethodChannel('com.example.med_tracker/alarm_audio');

  static Future<void>? _initFuture;
  static AlarmPayload? _pendingLaunchAlarm;
  static bool _isAlarmOpen = false;
  static Timer? _foregroundWatcher;
  static final Set<String> _firedTodayKeys = {};

  static Future<void> init() => _initFuture ??= _init();

  static Future<void> _init() async {
    tzdata.initializeTimeZones();
    await _configureLocalTimeZone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    // Check if the app was launched directly by a full-screen alarm intent.
    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        final payload = AlarmPayload.tryDecode(
          launchDetails?.notificationResponse?.payload,
        );
        if (payload != null) {
          _pendingLaunchAlarm = payload;
          openPendingAlarmIfAny();
        }
      }
    } catch (_) {}

    // Request Android notification permission (Android 13+).
    // Avoid launching system Settings intents (exact alarm / full-screen)
    // back-to-back on startup, which can trigger Android's tapjacking block.
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (_) {}

    await _rescheduleAll();
    _startForegroundWatcher();
  }

  static void _onNotificationResponse(NotificationResponse response) {
    final payload = AlarmPayload.tryDecode(response.payload);
    if (payload != null) {
      openAlarmScreen(payload);
    }
  }

  /// Opens any alarm that launched the app from a locked/terminated state.
  static void openPendingAlarmIfAny() {
    final pending = _pendingLaunchAlarm;
    if (pending == null) return;
    if (navigatorKey.currentState == null) return;
    _pendingLaunchAlarm = null;
    openAlarmScreen(pending);
  }

  static Future<void> openAlarmScreen(
    AlarmPayload payload, {
    bool playSound = true,
  }) async {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingLaunchAlarm = payload;
      return;
    }
    if (_isAlarmOpen) return;
    _isAlarmOpen = true;
    try {
      await nav.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => AlarmScreen(payload: payload, playSound: playSound),
        ),
      );
    } finally {
      _isAlarmOpen = false;
    }
  }

  // Native alarm audio & screen wake controls
  static Future<void> startAlarmAudio() async {
    try {
      await _audioChannel.invokeMethod('startAlarm');
    } catch (_) {}
  }

  static Future<void> stopAlarmAudio() async {
    try {
      await _audioChannel.invokeMethod('stopAlarm');
    } catch (_) {}
  }

  static Future<void> setKeepScreenOn(bool on) async {
    try {
      await _audioChannel.invokeMethod('setKeepScreenOn', on);
    } catch (_) {}
  }

  static Future<void> cancelNotificationById(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// Without this, `tz.local` stays UTC and every reminder fires offset by
  /// the device's UTC offset (e.g. 8 hours late at UTC+8).
  static Future<void> _configureLocalTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      return;
    } catch (e) {
      debugPrint(
          'NotificationService: timezone lookup failed ($e), using offset fallback');
    }
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(nowMs).offset == offsetMs) {
        tz.setLocalLocation(loc);
        return;
      }
    }
  }

  /// Watches scheduled times while the app is open in the foreground so the
  /// full-screen AlarmScreen appears even if Android only shows a banner.
  static void _startForegroundWatcher() {
    _foregroundWatcher?.cancel();
    _foregroundWatcher = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_isAlarmOpen) return;
      try {
        final now = DateTime.now();
        final db = DatabaseHelper.instance;
        final todayStr = db.formatDate(now);
        final hhmm =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

        final meds = await db.getActiveMedications();
        final logs = await db.getLogsForDate(todayStr);

        for (final med in meds) {
          if (med.id == null) continue;
          for (int i = 0; i < med.timeList.length; i++) {
            final t = med.timeList[i].trim();
            if (t != hhmm) continue;
            final key = 'med_${med.id}_${todayStr}_$t';
            if (_firedTodayKeys.contains(key)) continue;

            final alreadyTaken = logs.any(
              (l) => l.medicationId == med.id && l.scheduledTime == t && l.isTaken,
            );
            if (alreadyTaken) continue;

            _firedTodayKeys.add(key);
            openAlarmScreen(
              AlarmPayload(
                notificationId: (med.id! * 10) + i,
                type: 'medication',
                itemId: med.id,
                title: med.name,
                subtitle: med.dosage,
                scheduledTime: t,
                iconKey: med.icon,
                colorHex: med.color,
              ),
            );
            return;
          }
        }
      } catch (_) {}
    });
  }

  static AndroidNotificationDetails _alarmNotificationDetails({
    required String channelId,
    required String channelName,
  }) {
    return AndroidNotificationDetails(
      channelId,
      channelName,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('alarm_sound'),
      fullScreenIntent: true,
      ongoing: true,
      autoCancel: false,
      additionalFlags: Int32List.fromList(<int>[4]), // FLAG_INSISTENT
    );
  }

  static Future<void> _scheduleZoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    required String payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } catch (_) {
      // Fallback if exact alarms are denied on the device
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    }
  }

  /// Cancels and reschedules all medication and appointment alarms (e.g., after backup restore).
  static Future<void> rescheduleAll() async {
    _firedTodayKeys.clear();
    await _rescheduleAll();
  }

  static Future<void> _rescheduleAll() async {
    try {
      await _plugin.cancelAll();
      final db = DatabaseHelper.instance;
      for (final med in await db.getActiveMedications()) {
        await _scheduleMedication(med);
      }
      for (final appt in await db.getAllAppointments()) {
        await _scheduleAppointment(appt);
      }
    } catch (e) {
      debugPrint('NotificationService: reschedule failed ($e)');
    }
  }

  static Future<void> scheduleForMedication(Medication med) async {
    await init();
    await _scheduleMedication(med);
  }

  static Future<void> _scheduleMedication(Medication med) async {
    if (med.id == null) return;
    for (int i = 0; i < med.timeList.length; i++) {
      try {
        final timeStr = med.timeList[i].trim();
        final parts = timeStr.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        final id = (med.id! * 10) + i;

        final now = tz.TZDateTime.now(tz.local);
        var scheduled =
            tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
        if (scheduled.isBefore(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }

        final payload = AlarmPayload(
          notificationId: id,
          type: 'medication',
          itemId: med.id,
          title: med.name,
          subtitle: med.dosage,
          scheduledTime: timeStr,
          iconKey: med.icon,
          colorHex: med.color,
        );

        await _scheduleZoned(
          id: id,
          title: 'Medication Alarm',
          body: med.dosage.isNotEmpty ? '${med.name} — ${med.dosage}' : med.name,
          scheduledDate: scheduled,
          details: NotificationDetails(
            android: _alarmNotificationDetails(
              channelId: 'med_alarms_v3',
              channelName: 'Medication Alarms',
            ),
          ),
          payload: payload.encode(),
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {}
    }
  }

  static Future<void> cancelForMedication(Medication med) async {
    if (med.id == null) return;
    await init();
    for (int i = 0; i < med.timeList.length; i++) {
      try {
        await _plugin.cancel(id: (med.id! * 10) + i);
      } catch (_) {}
    }
  }

  static Future<void> scheduleForAppointment(Appointment appt) async {
    await init();
    await _scheduleAppointment(appt);
  }

  static Future<void> _scheduleAppointment(Appointment appt) async {
    if (appt.id == null || appt.reminderMinutes <= 0) return;
    try {
      final dateParts = appt.date.split('-');
      final timeParts = appt.time.split(':');
      final year = int.parse(dateParts[0]);
      final month = int.parse(dateParts[1]);
      final day = int.parse(dateParts[2]);
      final hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);

      final appointmentDateTime =
          tz.TZDateTime(tz.local, year, month, day, hour, minute);
      final reminderTime =
          appointmentDateTime.subtract(Duration(minutes: appt.reminderMinutes));

      final now = tz.TZDateTime.now(tz.local);
      if (reminderTime.isBefore(now)) return;

      final notificationId = 100000 + appt.id!;
      final payload = AlarmPayload(
        notificationId: notificationId,
        type: 'appointment',
        itemId: appt.id,
        title: appt.title,
        subtitle: appt.hospital,
        scheduledTime: appt.time,
        colorHex: '5856D6',
      );

      await _scheduleZoned(
        id: notificationId,
        title: 'Appointment Alarm: ${appt.title}',
        body: 'At ${appt.hospital} • ${appt.time}',
        scheduledDate: reminderTime,
        details: NotificationDetails(
          android: _alarmNotificationDetails(
            channelId: 'appointment_alarms_v3',
            channelName: 'Hospital Appointment Alarms',
          ),
        ),
        payload: payload.encode(),
      );
    } catch (_) {}
  }

  static Future<void> cancelForAppointment(int id) async {
    await init();
    try {
      await _plugin.cancel(id: 100000 + id);
    } catch (_) {}
  }

  /// Schedules a one-shot snoozed alarm [minutes] from now.
  static Future<void> snoozeAlarm(
    AlarmPayload payload, {
    int minutes = 10,
  }) async {
    await init();
    final snoozeId = 900000 + (payload.notificationId % 99999);
    final snoozeTime = tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes));
    final snoozedPayload = AlarmPayload(
      notificationId: snoozeId,
      type: payload.type,
      itemId: payload.itemId,
      title: payload.title,
      subtitle: payload.subtitle.isNotEmpty
          ? '${payload.subtitle} (Snoozed)'
          : 'Snoozed reminder',
      scheduledTime: payload.scheduledTime,
      iconKey: payload.iconKey,
      colorHex: payload.colorHex,
    );

    await _scheduleZoned(
      id: snoozeId,
      title: 'Snoozed Alarm: ${payload.title}',
      body: payload.subtitle.isNotEmpty
          ? payload.subtitle
          : 'Time for your scheduled reminder',
      scheduledDate: snoozeTime,
      details: NotificationDetails(
        android: _alarmNotificationDetails(
          channelId: 'med_alarms_v3',
          channelName: 'Medication Alarms',
        ),
      ),
      payload: snoozedPayload.encode(),
    );
  }

  /// Schedules a real full-screen test alarm [delaySeconds] from now.
  static Future<void> scheduleTestAlarm({int delaySeconds = 5}) async {
    await init();
    final now = tz.TZDateTime.now(tz.local);
    final fireAt = now.add(Duration(seconds: delaySeconds));
    final hhmm =
        '${fireAt.hour.toString().padLeft(2, '0')}:${fireAt.minute.toString().padLeft(2, '0')}';

    final payload = AlarmPayload(
      notificationId: 999999,
      type: 'medication',
      title: 'Sample Medication',
      subtitle: '500 mg · 1 Tablet',
      scheduledTime: hhmm,
      iconKey: 'pill',
      colorHex: '007AFF',
    );

    await _scheduleZoned(
      id: 999999,
      title: 'Medication Alarm',
      body: 'Sample Medication — 500 mg · 1 Tablet',
      scheduledDate: fireAt,
      details: NotificationDetails(
        android: _alarmNotificationDetails(
          channelId: 'med_alarms_v3',
          channelName: 'Medication Alarms',
        ),
      ),
      payload: payload.encode(),
    );
  }
}
