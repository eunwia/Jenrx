import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;
import '../db/database_helper.dart';
import '../models/medication.dart';
import '../models/appointment.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Shared init future so init runs once and every schedule/cancel call
  /// waits for it (main() calls init() without awaiting it).
  static Future<void>? _initFuture;

  static Future<void> init() => _initFuture ??= _init();

  static Future<void> _init() async {
    tzdata.initializeTimeZones();
    await _configureLocalTimeZone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings: settings);

    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}

    // Reminders created by older builds were scheduled in UTC instead of the
    // device timezone. Rebuilding them on startup corrects those, and also
    // picks up timezone changes (e.g. travel).
    await _rescheduleAll();
  }

  /// Without this, `tz.local` stays UTC and every reminder fires offset by
  /// the device's UTC offset (e.g. 8 hours late at UTC+8).
  static Future<void> _configureLocalTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      return;
    } catch (e) {
      debugPrint('NotificationService: timezone lookup failed ($e), using offset fallback');
    }
    // Fallback: pick any IANA zone matching the device's current UTC offset.
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(nowMs).offset == offsetMs) {
        tz.setLocalLocation(loc);
        return;
      }
    }
  }

  static Future<void> _rescheduleAll() async {
    try {
      await _plugin.cancelAll();
      final db = DatabaseHelper.instance;
      for (final med in await db.getActiveMedications()) {
        await _scheduleMedication(med);
      }
      for (final appt in await db.getAllAppointments()) {
        await _scheduleAppointment(appt); // skips past reminders itself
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
        final parts = med.timeList[i].split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        final id = (med.id! * 10) + i; // unique id per med+time slot

        final now = tz.TZDateTime.now(tz.local);
        var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
        if (scheduled.isBefore(now)) scheduled = scheduled.add(const Duration(days: 1));

        await _plugin.zonedSchedule(
          id: id,
          title: 'Medication Reminder',
          body: '${med.name} — ${med.dosage}',
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'med_reminders',
              'Medication Reminders',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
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

      final appointmentDateTime = tz.TZDateTime(tz.local, year, month, day, hour, minute);
      final reminderTime = appointmentDateTime.subtract(Duration(minutes: appt.reminderMinutes));

      final now = tz.TZDateTime.now(tz.local);
      if (reminderTime.isBefore(now)) return;

      final notificationId = 100000 + appt.id!;

      await _plugin.zonedSchedule(
        id: notificationId,
        title: 'Hospital Appointment: ${appt.title}',
        body: 'At ${appt.hospital} • ${appt.time}',
        scheduledDate: reminderTime,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'appointment_reminders',
            'Hospital Appointments',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {}
  }

  static Future<void> cancelForAppointment(int id) async {
    await init();
    try {
      await _plugin.cancel(id: 100000 + id);
    } catch (_) {}
  }
}
