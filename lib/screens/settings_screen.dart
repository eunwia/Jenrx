import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/alarm_payload.dart';
import '../services/app_settings.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import 'manage_medications_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final settings = AppSettings.instance;
  bool _backupBusy = false;

  Future<void> _handleExportBackup() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    try {
      final result = await BackupService.exportBackup();
      if (!mounted || result.cancelled) return;
      _showFeedback(result.message, isError: !result.success);
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _handleImportBackup() async {
    if (_backupBusy) return;
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Restore from Backup?'),
        content: const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'This will replace your current medications, logs, blood pressure records, stock, and appointments with the selected backup file.\n\nTip: Export a backup first if you want to keep your current data.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Choose File'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _backupBusy = true);
    try {
      final result = await BackupService.importBackup();
      if (!mounted || result.cancelled) return;
      _showFeedback(result.message, isError: !result.success);
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  void _showFeedback(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : null,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 44),
        children: [
          // Section 1: Display & Appearance (iOS Settings style)
          InsetGroupedSection(
            title: 'Display & Appearance',
            dividerIndent: 58,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const IosIconBadge(
                      icon: CupertinoIcons.moon_fill,
                      color: AppColors.info,
                      size: 30,
                      iconSize: 17,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dark Mode',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          Text(
                            'True OLED black for night viewing',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: settings.themeMode == ThemeMode.dark,
                      activeTrackColor: AppColors.success,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => settings.setDarkMode(v));
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.textformat_size,
                          color: AppColors.primary,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Text Size',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary(isDark),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _sizeLabel(settings.textSize),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoSlidingSegmentedControl<AppTextSize>(
                        groupValue: settings.textSize,
                        backgroundColor: isDark
                            ? AppColors.darkSurfaceSubtle
                            : AppColors.lightBackground,
                        thumbColor:
                            isDark ? const Color(0xFF48484A) : Colors.white,
                        children: {
                          AppTextSize.small: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Small',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    settings.textSize == AppTextSize.small
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                          ),
                          AppTextSize.medium: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Medium',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    settings.textSize == AppTextSize.medium
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                          ),
                          AppTextSize.large: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Large',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    settings.textSize == AppTextSize.large
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                          ),
                        },
                        onValueChanged: (v) {
                          if (v != null) {
                            HapticFeedback.selectionClick();
                            setState(() => settings.setTextSize(v));
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceSubtle
                            : AppColors.lightBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.eye,
                            size: 15,
                            color: isDark
                                ? AppColors.primaryDark
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Preview: Take 1 Tablet with water',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 2: Medications & Alarms
          InsetGroupedSection(
            title: 'Medications & Alarms',
            dividerIndent: 58,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: () =>
                      pushIos(context, const ManageMedicationsScreen()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.capsule_fill,
                          color: AppColors.success,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Manage Medications',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                'Edit schedules, dosages, or archive',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          size: 16,
                          color: AppColors.textTertiary(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: () {
                    final now = DateTime.now();
                    final hhmm =
                        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
                    NotificationService.openAlarmScreen(
                      AlarmPayload(
                        notificationId: 999998,
                        type: 'medication',
                        title: 'Amlodipine',
                        subtitle: '5 mg · 1 Tablet',
                        scheduledTime: hhmm,
                        iconKey: 'pill',
                        colorHex: '007AFF',
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.alarm_fill,
                          color: AppColors.warning,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Preview Alarm Clock',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                'Test full-screen ringtone & swipe-to-stop',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          size: 16,
                          color: AppColors.textTertiary(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: () async {
                    await NotificationService.scheduleTestAlarm(delaySeconds: 5);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text(
                            'Alarm scheduled in 5 seconds — lock your phone to test!'),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.bell_fill,
                          color: AppColors.healthPink,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Test Lock-Screen Alarm (5s)',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                'Fires in 5 seconds to test wake & full-screen alert',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          size: 16,
                          color: AppColors.textTertiary(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Section 3: Language
          InsetGroupedSection(
            title: 'Language',
            dividerIndent: 16,
            children: AppLanguage.values.map((lang) {
              final isSelected = settings.language == lang;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => settings.setLanguage(lang));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _label(lang),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ),
                        if (isSelected)
                          Icon(
                            CupertinoIcons.checkmark_alt,
                            color: isDark
                                ? AppColors.primaryDark
                                : AppColors.primary,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          // Section 4: Backup & Restore
          InsetGroupedSection(
            title: 'Backup & Restore',
            dividerIndent: 58,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: _backupBusy ? null : _handleExportBackup,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.cloud_upload_fill,
                          color: AppColors.primary,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export Backup',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                'Save a copy of all records to Downloads or Drive',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          size: 16,
                          color: AppColors.textTertiary(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: _backupBusy ? null : _handleImportBackup,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.cloud_download_fill,
                          color: AppColors.success,
                          size: 30,
                          iconSize: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Restore from Backup',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                'Import a previously saved .db backup file',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          size: 16,
                          color: AppColors.textTertiary(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Section 5: About & Data Privacy
          InsetGroupedSection(
            title: 'About & Privacy',
            dividerIndent: 58,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const IosIconBadge(
                      icon: CupertinoIcons.lock_shield_fill,
                      color: AppColors.teal,
                      size: 30,
                      iconSize: 17,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '100% Offline & Private',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'All health records stay securely on your device',
                            softWrap: true,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'JCares Med Tracker',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'v1.0.1+2',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textTertiary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _sizeLabel(AppTextSize size) => switch (size) {
        AppTextSize.small => 'Small',
        AppTextSize.medium => 'Default',
        AppTextSize.large => 'Large',
      };

  String _label(AppLanguage l) => switch (l) {
        AppLanguage.english => 'English',
        AppLanguage.tagalog => 'Tagalog (Filipino)',
        AppLanguage.bisaya => 'Bisaya (Cebuano)',
      };
}
