import 'dart:convert';

class AlarmPayload {
  final int notificationId;
  final String type; // 'medication' | 'appointment'
  final int? itemId;
  final String title;
  final String subtitle;
  final String scheduledTime; // HH:mm
  final String? iconKey;
  final String? colorHex;

  const AlarmPayload({
    required this.notificationId,
    required this.type,
    this.itemId,
    required this.title,
    required this.subtitle,
    required this.scheduledTime,
    this.iconKey,
    this.colorHex,
  });

  bool get isMedication => type == 'medication';

  Map<String, dynamic> toJson() => {
        'notificationId': notificationId,
        'type': type,
        'itemId': itemId,
        'title': title,
        'subtitle': subtitle,
        'scheduledTime': scheduledTime,
        'iconKey': iconKey,
        'colorHex': colorHex,
      };

  String encode() => jsonEncode(toJson());

  static AlarmPayload? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AlarmPayload(
        notificationId: (map['notificationId'] as num?)?.toInt() ?? 0,
        type: (map['type'] as String?) ?? 'medication',
        itemId: (map['itemId'] as num?)?.toInt(),
        title: (map['title'] as String?) ?? 'Medication Reminder',
        subtitle: (map['subtitle'] as String?) ?? '',
        scheduledTime: (map['scheduledTime'] as String?) ?? '08:00',
        iconKey: map['iconKey'] as String?,
        colorHex: map['colorHex'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}
