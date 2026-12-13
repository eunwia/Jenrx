import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../db/database_helper.dart';
import '../l10n/strings.dart';
import '../models/med_log.dart';
import '../models/appointment.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';
import '../widgets/custom_bottom_sheet.dart';
import '../widgets/empty_state.dart';

class CalendarScreen extends StatefulWidget {
  final VoidCallback? onOpenKit;
  final VoidCallback? onOpenSettings;

  const CalendarScreen({
    super.key,
    this.onOpenKit,
    this.onOpenSettings,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  // 0: Medications, 1: Appointments
  int _activeTab = 0;

  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<String, String> _compliance = {};

  DateTime _apptFocusedDay = DateTime.now();
  DateTime? _apptSelectedDay;
  List<Appointment> _allAppointments = [];
  Set<String> _appointmentDates = {};
  bool _loadingAppts = true;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _apptSelectedDay = null;
    _loadMedMonth(_focusedDay);
    _loadAppointments();
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _loadMedMonth(_focusedDay),
      _loadAppointments(),
    ]);
  }

  Future<void> _loadMedMonth(DateTime day) async {
    final data = await DatabaseHelper.instance
        .getComplianceForMonth(day.year, day.month);
    if (!mounted) return;
    setState(() => _compliance = data);
  }

  Future<void> _loadAppointments() async {
    final db = DatabaseHelper.instance;
    final list = await db.getAllAppointments();
    final dates = await db.getAppointmentDatesForMonth(
        _apptFocusedDay.year, _apptFocusedDay.month);
    if (!mounted) return;
    setState(() {
      _allAppointments = list;
      _appointmentDates = dates;
      _loadingAppts = false;
    });
  }

  Color? _medDotColor(DateTime day) {
    final key = DatabaseHelper.instance.formatDate(day);
    switch (_compliance[key]) {
      case 'green':
        return AppColors.success;
      case 'yellow':
        return AppColors.warning;
      case 'red':
        return AppColors.danger;
      default:
        return null;
    }
  }

  Future<void> _showMedDayDetail(DateTime day) async {
    final dateStr = DatabaseHelper.instance.formatDate(day);
    final meds = await DatabaseHelper.instance.getActiveMedications();
    final medById = {for (var m in meds) m.id: m};
    List<MedLog> logs = await DatabaseHelper.instance.getLogsForDate(dateStr);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;
          final takenCount = logs.where((l) => l.isTaken).length;

          return CustomBottomSheet(
            title: formatDateReadable(dateStr),
            subtitle: logs.isEmpty
                ? 'No medications logged'
                : '$takenCount of ${logs.length} doses taken',
            child: logs.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        Icon(
                          CupertinoIcons.calendar_badge_minus,
                          size: 40,
                          color: AppColors.textTertiary(isDark),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No dose entries for this day.',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: logs.map((log) {
                      final med = medById[log.medicationId];
                      final taken = log.isTaken;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceSubtle
                              : AppColors.lightBackground,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            IosIconBadge(
                              icon: taken
                                  ? CupertinoIcons.checkmark_alt
                                  : CupertinoIcons.xmark,
                              color:
                                  taken ? AppColors.success : AppColors.danger,
                              size: 34,
                              iconSize: 17,
                              filled: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    med?.name ?? 'Unknown Medication',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary(isDark),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatTime12(log.scheduledTime) +
                                        (taken &&
                                                log.takenAt != null &&
                                                log.takenAt!.length >= 16
                                            ? ' · Taken at ${formatTime12(log.takenAt!.substring(11, 16))}'
                                            : (taken ? ' · Taken' : ' · Missed')),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary(isDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(32, 32),
                              onPressed: () async {
                                final confirm = await showIosConfirmDialog(
                                  context: modalContext,
                                  title: 'Delete Entry?',
                                  message:
                                      'Are you sure you want to delete this log entry?',
                                  confirmLabel: 'Delete',
                                );
                                if (confirm) {
                                  await DatabaseHelper.instance
                                      .deleteLog(log.id!);
                                  final refreshed = await DatabaseHelper
                                      .instance
                                      .getLogsForDate(dateStr);
                                  setSheetState(() => logs = refreshed);
                                  _loadMedMonth(_focusedDay);
                                }
                              },
                              child: Icon(
                                CupertinoIcons.trash,
                                size: 18,
                                color: AppColors.textTertiary(isDark),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          );
        },
      ),
    );
  }

  Future<void> _pickIosDate(
    BuildContext ctx,
    DateTime initial,
    ValueChanged<DateTime> onPicked,
  ) async {
    DateTime temp = initial;
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    await showCupertinoModalPopup(
      context: ctx,
      builder: (popupCtx) => Container(
        height: 290,
        color: isDark ? AppColors.darkCard : Colors.white,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    child: const Text('Cancel'),
                    onPressed: () => Navigator.pop(popupCtx),
                  ),
                  CupertinoButton(
                    child: const Text('Done',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    onPressed: () {
                      onPicked(temp);
                      Navigator.pop(popupCtx);
                    },
                  ),
                ],
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: initial,
                  minimumYear: 2024,
                  maximumYear: 2032,
                  onDateTimeChanged: (d) => temp = d,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickIosTime(
    BuildContext ctx,
    String currentHHmm,
    ValueChanged<String> onPicked,
  ) async {
    final parts = currentHHmm.split(':');
    final now = DateTime.now();
    DateTime temp = DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(parts[0]) ?? 9,
      int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    await showCupertinoModalPopup(
      context: ctx,
      builder: (popupCtx) => Container(
        height: 290,
        color: isDark ? AppColors.darkCard : Colors.white,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    child: const Text('Cancel'),
                    onPressed: () => Navigator.pop(popupCtx),
                  ),
                  CupertinoButton(
                    child: const Text('Done',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    onPressed: () {
                      final formatted =
                          '${temp.hour.toString().padLeft(2, '0')}:${temp.minute.toString().padLeft(2, '0')}';
                      onPicked(formatted);
                      Navigator.pop(popupCtx);
                    },
                  ),
                ],
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  initialDateTime: temp,
                  onDateTimeChanged: (d) => temp = d,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAppointmentForm({Appointment? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final hospitalCtrl = TextEditingController(text: existing?.hospital ?? '');
    final doctorCtrl = TextEditingController(text: existing?.doctor ?? '');
    final locationCtrl = TextEditingController(text: existing?.location ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String selectedDate = existing?.date ??
        DatabaseHelper.instance.formatDate(_apptSelectedDay ?? DateTime.now());
    String selectedTime = existing?.time ?? '09:00';
    int reminderMinutes = existing?.reminderMinutes ?? 60;
    String? titleError;
    String? hospitalError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;

          return CustomBottomSheet(
            title: existing != null ? 'Edit Appointment' : 'New Appointment',
            subtitle: 'Consultations, lab tests, or clinic visits',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: const TextStyle(fontSize: 15),
                  onChanged: (_) {
                    if (titleError != null) {
                      setSheetState(() => titleError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Appointment Title *',
                    hintText: 'e.g. Cardiologist Checkup, Blood Test',
                    errorText: titleError,
                    prefixIcon: const Icon(
                      CupertinoIcons.calendar_badge_plus,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hospitalCtrl,
                  style: const TextStyle(fontSize: 15),
                  onChanged: (_) {
                    if (hospitalError != null) {
                      setSheetState(() => hospitalError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Hospital or Clinic *',
                    hintText: 'e.g. St. Luke’s Medical Center',
                    errorText: hospitalError,
                    prefixIcon: const Icon(
                      CupertinoIcons.building_2_fill,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: doctorCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Doctor / Specialist (optional)',
                    hintText: 'e.g. Dr. Emily Santos',
                    prefixIcon: Icon(CupertinoIcons.person, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _pickIosDate(
                          modalContext,
                          DateTime.tryParse(selectedDate) ?? DateTime.now(),
                          (d) => setSheetState(() {
                            selectedDate =
                                DatabaseHelper.instance.formatDate(d);
                          }),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceSubtle
                                : AppColors.lightBackground,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                CupertinoIcons.calendar,
                                size: 18,
                                color: AppColors.info,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Date',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary(isDark),
                                      ),
                                    ),
                                    Text(
                                      selectedDate,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _pickIosTime(
                          modalContext,
                          selectedTime,
                          (t) => setSheetState(() => selectedTime = t),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceSubtle
                                : AppColors.lightBackground,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                CupertinoIcons.clock,
                                size: 18,
                                color: AppColors.info,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Time',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary(isDark),
                                      ),
                                    ),
                                    Text(
                                      formatTime12(selectedTime),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: locationCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Room / Building (optional)',
                    hintText: 'e.g. Bldg B, 3rd Floor, Room 302',
                    prefixIcon: Icon(CupertinoIcons.location, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Preparation Notes (optional)',
                    hintText: 'e.g. Bring previous lab results, 8h fasting',
                    prefixIcon: Icon(CupertinoIcons.doc_text, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: reminderMinutes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Reminder Alert',
                    prefixIcon: Icon(CupertinoIcons.bell, size: 19),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('No reminder')),
                    DropdownMenuItem(
                        value: 30, child: Text('30 minutes before')),
                    DropdownMenuItem(value: 60, child: Text('1 hour before')),
                    DropdownMenuItem(value: 120, child: Text('2 hours before')),
                    DropdownMenuItem(value: 1440, child: Text('1 day before')),
                  ],
                  onChanged: (v) =>
                      setSheetState(() => reminderMinutes = v ?? 60),
                ),
                const SizedBox(height: 18),
                if (titleError != null || hospitalError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.exclamationmark_circle_fill,
                            size: 17,
                            color: AppColors.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              titleError != null && hospitalError != null
                                  ? 'Please enter the appointment title and hospital/clinic.'
                                  : (titleError ?? hospitalError!),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                CupertinoButton(
                  color: AppColors.info,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    final hospital = hospitalCtrl.text.trim();
                    if (title.isEmpty || hospital.isEmpty) {
                      HapticFeedback.heavyImpact();
                      setSheetState(() {
                        titleError = title.isEmpty
                            ? 'Appointment title is required'
                            : null;
                        hospitalError = hospital.isEmpty
                            ? 'Hospital or clinic is required'
                            : null;
                      });
                      return;
                    }

                    final appt = Appointment(
                      id: existing?.id,
                      title: title,
                      hospital: hospital,
                      doctor: doctorCtrl.text.trim().isEmpty
                          ? null
                          : doctorCtrl.text.trim(),
                      date: selectedDate,
                      time: selectedTime,
                      location: locationCtrl.text.trim().isEmpty
                          ? null
                          : locationCtrl.text.trim(),
                      notes: notesCtrl.text.trim().isEmpty
                          ? null
                          : notesCtrl.text.trim(),
                      reminderMinutes: reminderMinutes,
                    );

                    final db = DatabaseHelper.instance;
                    if (existing != null) {
                      await NotificationService.cancelForAppointment(
                          existing.id!);
                      await db.updateAppointment(appt);
                      await NotificationService.scheduleForAppointment(appt);
                    } else {
                      final id = await db.insertAppointment(appt);
                      await NotificationService.scheduleForAppointment(
                          appt.copyWith(id: id));
                    }

                    if (bottomSheetContext.mounted) {
                      Navigator.pop(bottomSheetContext);
                    }
                    _loadAppointments();
                  },
                  child: Text(
                    existing != null ? 'Save Changes' : 'Save Appointment',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (existing != null) ...[
                  const SizedBox(height: 10),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    onPressed: () async {
                      final confirm = await showIosConfirmDialog(
                        context: modalContext,
                        title: 'Delete Appointment?',
                        message:
                            'Remove appointment for "${existing.title}"?',
                        confirmLabel: 'Delete',
                      );
                      if (confirm) {
                        await NotificationService.cancelForAppointment(
                            existing.id!);
                        await DatabaseHelper.instance
                            .deleteAppointment(existing.id!);
                        if (bottomSheetContext.mounted) {
                          Navigator.pop(bottomSheetContext);
                        }
                        _loadAppointments();
                      }
                    },
                    child: const Text(
                      'Delete Appointment',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateKicker = DateFormat('EEEE, MMMM d').format(DateTime.now());
    final bottomPad = MediaQuery.of(context).padding.bottom + 84;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverRefreshControl(onRefresh: _refreshAll),
          SliverToBoxAdapter(
            child: IosLargeTitleBar(
              title: AppStrings.t('schedule'),
              kicker: dateKicker,
              actions: [
                if (_activeTab == 1)
                  IosNavIconButton(
                    icon: CupertinoIcons.add,
                    color: AppColors.info,
                    tooltip: AppStrings.t('schedule_appointment'),
                    onPressed: () => _openAppointmentForm(),
                  ),
                if (widget.onOpenSettings != null)
                  IosNavIconButton(
                    icon: CupertinoIcons.gear_solid,
                    color: AppColors.textSecondary(isDark),
                    tooltip: AppStrings.t('settings'),
                    onPressed: widget.onOpenSettings!,
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<int>(
                    groupValue: _activeTab,
                    backgroundColor: isDark
                        ? AppColors.darkCard
                        : const Color(0xFFE5E5EA),
                    thumbColor:
                        isDark ? AppColors.darkSurfaceSubtle : Colors.white,
                    children: {
                      0: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Text(
                          AppStrings.t('medications'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: _activeTab == 0
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                      ),
                      1: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Text(
                          AppStrings.t('appointments'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: _activeTab == 1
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
                        setState(() => _activeTab = v);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 14),
                if (_activeTab == 0)
                  _buildMedicationCalendarView(isDark)
                else
                  _buildHospitalAppointmentsView(isDark),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationCalendarView(bool isDark) {
    final perfectDays = _compliance.values.where((v) => v == 'green').length;
    final partialDays = _compliance.values.where((v) => v == 'yellow').length;
    final missedDays = _compliance.values.where((v) => v == 'red').length;
    final totalLoggedDays = perfectDays + partialDays + missedDays;
    final adherencePct = totalLoggedDays > 0
        ? ((perfectDays / totalLoggedDays) * 100).round()
        : 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              HealthProgressRing(
                progress: adherencePct / 100.0,
                size: 74,
                strokeWidth: 8,
                color: adherencePct >= 80
                    ? AppColors.success
                    : AppColors.warning,
                center: Text(
                  '$adherencePct%',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$perfectDays perfect ${perfectDays == 1 ? 'day' : 'days'}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.t('tap_date_logs'),
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(isDark),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _buildLegendItem(AppColors.success,
                            '$perfectDays ${AppStrings.t('legend_full')}', isDark),
                        _buildLegendItem(AppColors.warning,
                            '$partialDays ${AppStrings.t('legend_partial')}', isDark),
                        _buildLegendItem(AppColors.danger,
                            '$missedDays ${AppStrings.t('legend_missed')}', isDark),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: TableCalendar(
            firstDay: DateTime(2024, 1, 1),
            lastDay: DateTime(2030, 12, 31),
            focusedDay: _focusedDay,
            availableGestures: AvailableGestures.horizontalSwipe,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: AppColors.textPrimary(isDark),
              ),
              leftChevronIcon: Icon(
                CupertinoIcons.chevron_back,
                size: 19,
                color: isDark ? AppColors.primaryDark : AppColors.primary,
              ),
              rightChevronIcon: Icon(
                CupertinoIcons.chevron_forward,
                size: 19,
                color: isDark ? AppColors.primaryDark : AppColors.primary,
              ),
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary(isDark),
              ),
              weekendStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary(isDark),
              ),
            ),
            calendarStyle: CalendarStyle(
              todayDecoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              todayTextStyle: TextStyle(
                color: isDark ? AppColors.primaryDark : AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
              selectedDecoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              defaultTextStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary(isDark),
              ),
              weekendTextStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary(isDark),
              ),
              outsideDaysVisible: false,
            ),
            onPageChanged: (day) {
              _focusedDay = day;
              _loadMedMonth(day);
            },
            onDaySelected: (selected, focused) {
              setState(() {
                _selectedDay = selected;
                _focusedDay = focused;
              });
              _showMedDayDetail(selected);
            },
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                final color = _medDotColor(day);
                if (color == null) return null;
                return Container(
                  margin: const EdgeInsets.only(top: 26),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openAllAppointmentsView() async {
    await pushIos(
      context,
      _AllAppointmentsScreen(
        onAdd: () async {
          await _openAppointmentForm();
        },
        onEdit: (appt) async {
          await _openAppointmentForm(existing: appt);
        },
        buildRow: (appt, isDark, onTap) => _buildAppointmentRow(
          appt,
          isDark,
          onTapOverride: onTap,
        ),
      ),
    );
    _loadAppointments();
  }

  Widget _buildHospitalAppointmentsView(bool isDark) {
    if (_loadingAppts) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CupertinoActivityIndicator(radius: 13)),
      );
    }

    final todayStr = DatabaseHelper.instance.formatDate(DateTime.now());
    final selectedDayStr = _apptSelectedDay != null
        ? DatabaseHelper.instance.formatDate(_apptSelectedDay!)
        : null;

    final upcomingAppointments = _allAppointments
        .where((a) => a.date.compareTo(todayStr) >= 0)
        .toList()
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        return cmp != 0 ? cmp : a.time.compareTo(b.time);
      });

    final upcomingCount = upcomingAppointments.length;

    final List<Appointment> displayedAppointments;
    final String listTitle;
    if (selectedDayStr != null) {
      displayedAppointments =
          _allAppointments.where((a) => a.date == selectedDayStr).toList();
      listTitle =
          'Visits on ${DateFormat('MMM d, yyyy').format(_apptSelectedDay!)}';
    } else if (upcomingAppointments.isNotEmpty) {
      displayedAppointments = upcomingAppointments;
      listTitle = AppStrings.t('upcoming_visits');
    } else {
      displayedAppointments = _allAppointments;
      listTitle = AppStrings.t('all_scheduled_visits');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  const IosIconBadge(
                    icon: CupertinoIcons.building_2_fill,
                    color: AppColors.info,
                    size: 46,
                    iconSize: 22,
                    filled: false,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          upcomingCount > 0
                              ? '$upcomingCount ${AppStrings.t('filter_upcoming').toLowerCase()}'
                              : AppStrings.t('no_upcoming_visits'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppStrings.t('appointments_subtitle'),
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CupertinoButton(
                      color: AppColors.info.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      minimumSize: const Size(36, 36),
                      onPressed: _openAllAppointmentsView,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            CupertinoIcons.list_bullet,
                            size: 16,
                            color: AppColors.info,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${AppStrings.t('view_all')} (${_allAppointments.length})',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.info,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  CupertinoButton(
                    color: AppColors.info,
                    borderRadius: BorderRadius.circular(12),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    minimumSize: const Size(36, 36),
                    onPressed: () => _openAppointmentForm(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.add,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppStrings.t('add'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: TableCalendar(
            firstDay: DateTime(2024, 1, 1),
            lastDay: DateTime(2030, 12, 31),
            focusedDay: _apptFocusedDay,
            availableGestures: AvailableGestures.horizontalSwipe,
            selectedDayPredicate: (day) => isSameDay(_apptSelectedDay, day),
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: AppColors.textPrimary(isDark),
              ),
              leftChevronIcon: const Icon(
                CupertinoIcons.chevron_back,
                size: 19,
                color: AppColors.info,
              ),
              rightChevronIcon: const Icon(
                CupertinoIcons.chevron_forward,
                size: 19,
                color: AppColors.info,
              ),
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary(isDark),
              ),
              weekendStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary(isDark),
              ),
            ),
            calendarStyle: CalendarStyle(
              todayDecoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              todayTextStyle: const TextStyle(
                color: AppColors.info,
                fontWeight: FontWeight.w700,
              ),
              selectedDecoration: const BoxDecoration(
                color: AppColors.info,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              defaultTextStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary(isDark),
              ),
              weekendTextStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary(isDark),
              ),
              outsideDaysVisible: false,
            ),
            onPageChanged: (day) {
              _apptFocusedDay = day;
              _loadAppointments();
            },
            onDaySelected: (selected, focused) {
              setState(() {
                if (isSameDay(_apptSelectedDay, selected)) {
                  _apptSelectedDay = null;
                } else {
                  _apptSelectedDay = selected;
                }
                _apptFocusedDay = focused;
              });
            },
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                final dateStr = DatabaseHelper.instance.formatDate(day);
                if (!_appointmentDates.contains(dateStr)) return null;
                return Container(
                  margin: const EdgeInsets.only(top: 26),
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.info,
                    shape: BoxShape.circle,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (displayedAppointments.isEmpty)
          AppCard(
            child: Column(
              children: [
                EmptyStateView(
                  icon: CupertinoIcons.calendar_badge_plus,
                  accentColor: AppColors.info,
                  title: selectedDayStr != null
                      ? AppStrings.t('no_visits_date')
                      : AppStrings.t('no_appointments_yet'),
                  description: selectedDayStr != null
                      ? AppStrings.t('appointments_subtitle')
                      : AppStrings.t('appointments_subtitle'),
                  actionLabel: selectedDayStr != null
                      ? AppStrings.t('show_all_upcoming')
                      : AppStrings.t('schedule_appointment'),
                  onAction: selectedDayStr != null
                      ? () => setState(() => _apptSelectedDay = null)
                      : () => _openAppointmentForm(),
                ),
              ],
            ),
          )
        else
          InsetGroupedSection(
            title: listTitle,
            trailing: GestureDetector(
              onTap: selectedDayStr != null
                  ? () => setState(() => _apptSelectedDay = null)
                  : _openAllAppointmentsView,
              child: Text(
                selectedDayStr != null
                    ? AppStrings.t('show_upcoming')
                    : AppStrings.t('view_all'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.info,
                ),
              ),
            ),
            margin: EdgeInsets.zero,
            dividerIndent: 62,
            children: displayedAppointments
                .map((appt) => _buildAppointmentRow(appt, isDark))
                .toList(),
          ),
      ],
    );
  }

  Widget _buildAppointmentRow(
    Appointment appt,
    bool isDark, {
    VoidCallback? onTapOverride,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor:
            (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        onTap: onTapOverride ?? () => _openAppointmentForm(existing: appt),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IosIconBadge(
                icon: CupertinoIcons.building_2_fill,
                color: AppColors.info,
                size: 38,
                iconSize: 19,
                filled: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            appt.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: formatTime12(appt.time),
                          variant: BadgeVariant.custom,
                          customColor: AppColors.info,
                          fontSize: 11,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      appt.hospital +
                          (appt.doctor != null && appt.doctor!.isNotEmpty
                              ? ' · ${appt.doctor}'
                              : ''),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary(isDark),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          formatDateReadable(appt.date),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textTertiary(isDark),
                          ),
                        ),
                        if (appt.reminderMinutes > 0)
                          Text(
                            '· ${appt.reminderMinutes >= 1440 ? '1d' : '${appt.reminderMinutes}m'} alert',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.primaryDark
                                  : AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                    if (appt.location != null &&
                        appt.location!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        appt.location!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Icon(
                  CupertinoIcons.chevron_forward,
                  size: 15,
                  color: AppColors.textTertiary(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary(isDark),
          ),
        ),
      ],
    );
  }
}

class _AllAppointmentsScreen extends StatefulWidget {
  final Future<void> Function() onAdd;
  final Future<void> Function(Appointment) onEdit;
  final Widget Function(Appointment appt, bool isDark, VoidCallback onTap)
      buildRow;

  const _AllAppointmentsScreen({
    required this.onAdd,
    required this.onEdit,
    required this.buildRow,
  });

  @override
  State<_AllAppointmentsScreen> createState() => _AllAppointmentsScreenState();
}

class _AllAppointmentsScreenState extends State<_AllAppointmentsScreen> {
  List<Appointment> _appointments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await DatabaseHelper.instance.getAllAppointments();
    if (!mounted) return;
    setState(() {
      _appointments = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayStr = DatabaseHelper.instance.formatDate(DateTime.now());

    final upcoming = _appointments
        .where((a) => a.date.compareTo(todayStr) >= 0)
        .toList()
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        return cmp != 0 ? cmp : a.time.compareTo(b.time);
      });

    final past = _appointments
        .where((a) => a.date.compareTo(todayStr) < 0)
        .toList()
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.time.compareTo(a.time);
      });

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t('all_appointments')),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: () async {
              await widget.onAdd();
              _load();
            },
            child: const Icon(
              CupertinoIcons.add,
              color: AppColors.info,
              size: 24,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : _appointments.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      AppCard(
                        child: EmptyStateView(
                          icon: CupertinoIcons.calendar_badge_plus,
                          accentColor: AppColors.info,
                          title: 'No Appointments Yet',
                          description:
                              'Schedule doctor checkups, lab tests, and hospital visits to see them all in one place.',
                          actionLabel: 'Schedule Appointment',
                          onAction: () async {
                            await widget.onAdd();
                            _load();
                          },
                        ),
                      ),
                    ],
                  ),
                )
              : CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    CupertinoSliverRefreshControl(onRefresh: _load),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          if (upcoming.isNotEmpty)
                            InsetGroupedSection(
                              title:
                                  '${AppStrings.t('filter_upcoming')} (${upcoming.length})',
                              dividerIndent: 62,
                              children: upcoming
                                  .map(
                                    (appt) => widget.buildRow(
                                      appt,
                                      isDark,
                                      () async {
                                        await widget.onEdit(appt);
                                        _load();
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          if (past.isNotEmpty)
                            InsetGroupedSection(
                              title:
                                  '${AppStrings.t('past_visits')} (${past.length})',
                              dividerIndent: 62,
                              children: past
                                  .map(
                                    (appt) => widget.buildRow(
                                      appt,
                                      isDark,
                                      () async {
                                        await widget.onEdit(appt);
                                        _load();
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                        ]),
                      ),
                    ),
                  ],
                ),
    );
  }
}
