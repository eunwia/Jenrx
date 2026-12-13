import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/alarm_payload.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../utils/med_icons.dart';

class AlarmScreen extends StatefulWidget {
  final AlarmPayload payload;
  final bool playSound;

  const AlarmScreen({
    super.key,
    required this.payload,
    this.playSound = true,
  });

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _shimmerCtrl;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  double _dragProgress = 0.0;
  double _thumbGrabOffset = 29.0;
  bool _isDragging = false;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });

    if (widget.playSound) {
      NotificationService.startAlarmAudio();
    }
    NotificationService.setKeepScreenOn(true);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pulseCtrl.dispose();
    _shimmerCtrl.dispose();
    NotificationService.stopAlarmAudio();
    NotificationService.setKeepScreenOn(false);
    super.dispose();
  }

  Future<void> _stopAlarm({required bool markTaken}) async {
    if (_dismissing) return;
    _dismissing = true;
    HapticFeedback.heavyImpact();

    await NotificationService.stopAlarmAudio();
    await NotificationService.cancelNotificationById(widget.payload.notificationId);

    if (markTaken &&
        widget.payload.isMedication &&
        widget.payload.itemId != null) {
      try {
        final db = DatabaseHelper.instance;
        await db.ensureLogsForToday();
        final today = db.formatDate(DateTime.now());
        final logs = await db.getLogsForDate(today);
        for (final log in logs) {
          if (log.medicationId == widget.payload.itemId &&
              log.scheduledTime == widget.payload.scheduledTime &&
              !log.isTaken &&
              log.id != null) {
            await db.markTaken(log.id!, DateTime.now().toIso8601String());
            break;
          }
        }
      } catch (_) {}
    }

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _snoozeAlarm() async {
    if (_dismissing) return;
    _dismissing = true;
    HapticFeedback.mediumImpact();

    await NotificationService.stopAlarmAudio();
    await NotificationService.cancelNotificationById(widget.payload.notificationId);
    await NotificationService.snoozeAlarm(widget.payload, minutes: 10);

    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.payload;
    final accent = payload.colorHex != null
        ? colorFromHex(payload.colorHex)
        : (payload.isMedication ? AppColors.primary : AppColors.info);

    final timeStr = DateFormat('h:mm').format(_now);
    final periodStr = DateFormat('a').format(_now);
    final dateStr = DateFormat('EEEE, MMMM d').format(_now);

    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xFF07070A),
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Subtle pulsing radial glow behind the clock (iOS Lock Screen feel)
              AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (context, _) {
                  final alpha = 0.14 + (_pulseCtrl.value * 0.12);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.35),
                        radius: 1.05,
                        colors: [
                          accent.withValues(alpha: alpha),
                          const Color(0xFF07070A),
                        ],
                      ),
                    ),
                  );
                },
              ),

              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // Top Alarm Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _pulseCtrl,
                              builder: (_, child) => Transform.scale(
                                scale: 0.92 + (_pulseCtrl.value * 0.16),
                                child: child,
                              ),
                              child: Icon(
                                CupertinoIcons.bell_fill,
                                size: 15,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              payload.isMedication
                                  ? 'MEDICATION ALARM'
                                  : 'APPOINTMENT ALARM',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(flex: 2),

                      // Giant iPhone Lock-Screen Clock
                      Text(
                        dateStr,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            timeStr,
                            style: const TextStyle(
                              fontSize: 78,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -3.0,
                              height: 1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            periodStr,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // Medication / Appointment Info Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                payload.isMedication
                                    ? iconForKey(payload.iconKey)
                                    : CupertinoIcons.building_2_fill,
                                color: accent,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    payload.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.4,
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (payload.subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      payload.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color:
                                            Colors.white.withValues(alpha: 0.75),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Scheduled for ${formatTime12(payload.scheduledTime)}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(flex: 3),

                      // Classic iPhone Amber Snooze Pill
                      SizedBox(
                        width: 210,
                        child: CupertinoButton(
                          color: const Color(0xFFFF9F0A),
                          borderRadius: BorderRadius.circular(100),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          onPressed: _snoozeAlarm,
                          child: const Text(
                            'Snooze · 10 min',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // iPhone-style "Slide to Stop" Track
                      _buildSlideToStop(accent, payload.isMedication),

                      if (payload.isMedication) ...[
                        const SizedBox(height: 14),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          onPressed: () => _stopAlarm(markTaken: false),
                          child: Text(
                            'Stop without marking taken',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                      ] else
                        const SizedBox(height: 18),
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

  Widget _buildSlideToStop(Color accent, bool isMedication) {
    const double trackHeight = 68;
    const double thumbSize = 58;
    const double padding = 5;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel =
            (constraints.maxWidth - thumbSize - (padding * 2)).clamp(1.0, 1000.0);
        final thumbLeft = padding + (_dragProgress * maxTravel);
        final readyToTrigger = _dragProgress >= 0.72;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (details) {
            if (_dismissing) return;
            _isDragging = true;
            _thumbGrabOffset =
                (details.localPosition.dx - thumbLeft).clamp(0.0, thumbSize);
          },
          onHorizontalDragUpdate: (details) {
            if (_dismissing || !_isDragging) return;
            final nextLeft = (details.localPosition.dx - _thumbGrabOffset)
                .clamp(padding, padding + maxTravel);
            final nextProgress = ((nextLeft - padding) / maxTravel).clamp(0.0, 1.0);
            setState(() => _dragProgress = nextProgress);
            if (nextProgress >= 0.96) {
              _isDragging = false;
              HapticFeedback.mediumImpact();
              _stopAlarm(markTaken: isMedication);
            }
          },
          onHorizontalDragEnd: (_) {
            if (_dismissing || !_isDragging) return;
            _isDragging = false;
            if (_dragProgress >= 0.72) {
              HapticFeedback.mediumImpact();
              setState(() => _dragProgress = 1.0);
              _stopAlarm(markTaken: isMedication);
            } else {
              HapticFeedback.lightImpact();
              setState(() => _dragProgress = 0.0);
            }
          },
          onHorizontalDragCancel: () {
            if (_dismissing) return;
            _isDragging = false;
            setState(() => _dragProgress = 0.0);
          },
          child: Container(
            height: trackHeight,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: readyToTrigger
                    ? AppColors.success.withValues(alpha: 0.6)
                    : Colors.white.withValues(alpha: 0.14),
                width: 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Subtle progress fill behind the thumb
                if (_dragProgress > 0.01)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: (thumbLeft + thumbSize + padding)
                        .clamp(trackHeight, constraints.maxWidth),
                    child: Container(
                      decoration: BoxDecoration(
                        color: (readyToTrigger ? AppColors.success : accent)
                            .withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),

                // Animated shimmer label
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Opacity(
                      opacity: (1.0 - (_dragProgress * 1.4)).clamp(0.0, 1.0),
                      child: AnimatedBuilder(
                        animation: _shimmerCtrl,
                        builder: (context, child) {
                          return ShaderMask(
                            shaderCallback: (bounds) {
                              final slide = (_shimmerCtrl.value * 2.0) - 0.5;
                              return LinearGradient(
                                begin: Alignment(-1.0 + slide * 2, 0),
                                end: Alignment(0.2 + slide * 2, 0),
                                colors: [
                                  Colors.white.withValues(alpha: 0.45),
                                  Colors.white,
                                  Colors.white.withValues(alpha: 0.45),
                                ],
                              ).createShader(bounds);
                            },
                            child: child,
                          );
                        },
                        child: Text(
                          isMedication ? 'slide to take & stop' : 'slide to stop',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Draggable circular thumb (smooth snap-back when not dragging)
                AnimatedPositioned(
                  duration: _isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  left: thumbLeft,
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      readyToTrigger
                          ? CupertinoIcons.checkmark_alt
                          : CupertinoIcons.chevron_right_2,
                      color: readyToTrigger
                          ? AppColors.success
                          : const Color(0xFF1C1C1E),
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
