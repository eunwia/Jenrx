import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../l10n/strings.dart';
import '../models/medication.dart';
import '../models/med_log.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';
import '../widgets/empty_state.dart';
import 'add_medication_screen.dart';
import 'stock_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onAddMedication;
  final VoidCallback? onOpenKit;
  final VoidCallback? onOpenSettings;

  const DashboardScreen({
    super.key,
    this.onAddMedication,
    this.onOpenKit,
    this.onOpenSettings,
  });

  @override
  DashboardScreenState createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _filter = 'all'; // 'all', 'pending', 'taken'
  int _lowStockCount = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final db = DatabaseHelper.instance;
    await db.ensureLogsForToday();
    final today = db.formatDate(DateTime.now());
    final meds = await db.getActiveMedications();
    final logs = await db.getLogsForDate(today);
    final medById = {for (var m in meds) m.id: m};

    final items = logs
        .where((log) => medById.containsKey(log.medicationId))
        .map((log) => {'log': log, 'med': medById[log.medicationId]!})
        .toList();

    items.sort((a, b) => (a['log'] as MedLog)
        .scheduledTime
        .compareTo((b['log'] as MedLog).scheduledTime));

    int lowCount = 0;
    try {
      final stockList = await db.getStock();
      for (final s in stockList) {
        final medId = s['medication_id'];
        if (medId != null && medById.containsKey(medId)) {
          final med = medById[medId]!;
          if (med.timeList.isNotEmpty) {
            final bought = DateTime.parse(s['date_bought']);
            final daysLeft = (s['quantity'] as int) / med.timeList.length;
            final runOut = bought.add(Duration(days: daysLeft.floor()));
            if (runOut.difference(DateTime.now()).inDays <= 5) {
              lowCount++;
            }
          }
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _items = items;
      _lowStockCount = lowCount;
      _loading = false;
    });
  }

  Future<void> _toggleTaken(MedLog log) async {
    HapticFeedback.mediumImpact();
    final db = DatabaseHelper.instance;
    if (log.isTaken) {
      await db.undoTaken(log.id!);
    } else {
      await db.markTaken(log.id!, DateTime.now().toIso8601String());
    }
    refresh();
  }

  Future<void> _addMed() async {
    if (widget.onAddMedication != null) {
      widget.onAddMedication!();
      return;
    }
    final result = await pushIos<bool>(context, const AddMedicationScreen());
    if (result == true) refresh();
  }

  void _openKit() {
    if (widget.onOpenKit != null) {
      widget.onOpenKit!();
      return;
    }
    pushIos(context, const StockScreen()).then((_) => refresh());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateKicker = DateFormat('EEEE, MMMM d').format(DateTime.now());
    final bottomPad = MediaQuery.of(context).padding.bottom + 84;

    final totalDoses = _items.length;
    final takenDoses = _items.where((i) => (i['log'] as MedLog).isTaken).length;
    final pendingDoses = totalDoses - takenDoses;
    final progress = totalDoses > 0 ? (takenDoses / totalDoses) : 0.0;

    final pendingItems =
        _items.where((i) => !(i['log'] as MedLog).isTaken).toList();
    String? nextMedName;
    String? nextMedTime;
    if (pendingItems.isNotEmpty) {
      final next = pendingItems.first;
      nextMedName = (next['med'] as Medication).name;
      nextMedTime = formatTime12((next['log'] as MedLog).scheduledTime);
    }

    final filteredItems = _items.where((i) {
      final isTaken = (i['log'] as MedLog).isTaken;
      if (_filter == 'pending') return !isTaken;
      if (_filter == 'taken') return isTaken;
      return true;
    }).toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverRefreshControl(onRefresh: refresh),
          SliverToBoxAdapter(
            child: IosLargeTitleBar(
              title: AppStrings.t('summary'),
              kicker: dateKicker,
              actions: [
                IosNavIconButton(
                  icon: CupertinoIcons.cube_box,
                  color: AppColors.teal,
                  tooltip: 'Medicine Kit & Stocks',
                  onPressed: _openKit,
                ),
                IosNavIconButton(
                  icon: CupertinoIcons.add,
                  tooltip: AppStrings.t('add_medication'),
                  onPressed: _addMed,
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
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator(radius: 13)),
            )
          else if (_items.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHealthRingHero(
                    progress: 0,
                    taken: 0,
                    total: 0,
                    nextMedName: null,
                    nextMedTime: null,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: EmptyStateView(
                      icon: CupertinoIcons.capsule_fill,
                      title: AppStrings.t('no_meds_today_title'),
                      description: AppStrings.t('no_meds_today_desc'),
                      actionLabel: AppStrings.t('add_medication'),
                      onAction: _addMed,
                    ),
                  ),
                ]),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Apple Health Progress Ring Hero Card
                  _buildHealthRingHero(
                    progress: progress,
                    taken: takenDoses,
                    total: totalDoses,
                    nextMedName: nextMedName,
                    nextMedTime: nextMedTime,
                    isDark: isDark,
                  ),

                  // Low Stock Alert Row
                  if (_lowStockCount > 0) ...[
                    const SizedBox(height: 12),
                    _buildLowStockCard(isDark),
                  ],

                  const SizedBox(height: 18),

                  // Native iOS Segmented Control Filter
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoSlidingSegmentedControl<String>(
                      groupValue: _filter,
                      backgroundColor: isDark
                          ? AppColors.darkCard
                          : const Color(0xFFE5E5EA),
                      thumbColor:
                          isDark ? AppColors.darkSurfaceSubtle : Colors.white,
                      children: {
                        'all': Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(
                            '${AppStrings.t('filter_all')} ($totalDoses)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _filter == 'all'
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ),
                        'pending': Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(
                            '${AppStrings.t('filter_upcoming')} ($pendingDoses)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _filter == 'pending'
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ),
                        'taken': Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(
                            '${AppStrings.t('filter_taken')} ($takenDoses)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _filter == 'taken'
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
                          setState(() => _filter = v);
                        }
                      },
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Today's Doses Inset Grouped List
                  if (filteredItems.isEmpty)
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 32,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            _filter == 'pending'
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.clock,
                            size: 36,
                            color: _filter == 'pending'
                                ? AppColors.success
                                : AppColors.textTertiary(isDark),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _filter == 'pending'
                                ? AppStrings.t('all_scheduled_taken')
                                : AppStrings.t('no_doses_taken_yet'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    InsetGroupedSection(
                      title: AppStrings.t('todays_medications'),
                      margin: EdgeInsets.zero,
                      dividerIndent: 70,
                      children: filteredItems.map((item) {
                        final MedLog log = item['log'];
                        final Medication med = item['med'];
                        return _buildMedicationRow(log, med, isDark);
                      }).toList(),
                    ),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHealthRingHero({
    required double progress,
    required int taken,
    required int total,
    required String? nextMedName,
    required String? nextMedTime,
    required bool isDark,
  }) {
    final pct = (progress * 100).round();
    final allDone = total > 0 && taken == total;
    final ringColor = allDone
        ? AppColors.success
        : (isDark ? AppColors.primaryDark : AppColors.primary);
    final ringSecondary = allDone ? AppColors.teal : AppColors.info;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.capsule_fill,
                size: 16,
                color: ringColor,
              ),
              const SizedBox(width: 6),
              Text(
                AppStrings.t('medications'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: ringColor,
                ),
              ),
              const Spacer(),
              if (allDone)
                StatusBadge(
                  label: AppStrings.t('all_done'),
                  icon: CupertinoIcons.checkmark_alt,
                  variant: BadgeVariant.success,
                  fontSize: 11,
                )
              else if (total > 0)
                Text(
                  '$pct% ${AppStrings.t('today')}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              HealthProgressRing(
                progress: total == 0 ? 0.0 : progress,
                size: 92,
                strokeWidth: 10,
                color: ringColor,
                secondaryColor: ringSecondary,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                    Text(
                      AppStrings.t('done'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$taken',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.8,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          TextSpan(
                            text: ' / $total ${AppStrings.t('doses')}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.3,
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (total == 0)
                      Text(
                        AppStrings.t('no_doses_scheduled'),
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary(isDark),
                        ),
                      )
                    else if (allDone)
                      Text(
                        AppStrings.t('all_doses_logged'),
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary(isDark),
                          height: 1.3,
                        ),
                      )
                    else if (nextMedName != null && nextMedTime != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceSubtle
                              : AppColors.lightBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.clock_fill,
                              size: 13,
                              color: ringColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Next: $nextMedName · $nextMedTime',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }

  Widget _buildLowStockCard(bool isDark) {
    return AppCard(
      onTap: _openKit,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const IosIconBadge(
            icon: CupertinoIcons.exclamationmark_triangle_fill,
            color: AppColors.warning,
            size: 34,
            iconSize: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_lowStockCount medication${_lowStockCount > 1 ? 's' : ''} running low',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
                Text(
                  'Check Medicine Kit & Stocks',
                  style: TextStyle(
                    fontSize: 13,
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
    );
  }

  Future<void> _deleteMedication(Medication med) async {
    if (med.id == null) return;
    await NotificationService.cancelForMedication(med);
    await DatabaseHelper.instance.archiveMedication(med.id!);
    refresh();
  }

  Widget _buildMedicationRow(MedLog log, Medication med, bool isDark) {
    final taken = log.isTaken;
    final medColor = colorFromHex(med.color);

    return Dismissible(
      key: ValueKey('med_log_${log.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 6),
            Icon(CupertinoIcons.trash_fill, color: Colors.white, size: 19),
          ],
        ),
      ),
      confirmDismiss: (_) => showIosConfirmDialog(
        context: context,
        title: 'Delete Medication?',
        message:
            'Are you sure you want to delete ${med.name}? Scheduled alarms for this medication will also be removed.',
        confirmLabel: 'Delete',
      ),
      onDismissed: (_) => _deleteMedication(med),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor:
            (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        onTap: () async {
          final result = await pushIos<bool>(
            context,
            AddMedicationScreen(existing: med),
          );
          if (result == true) refresh();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              // Squircle Medicine Icon
              IosIconBadge(
                icon: iconForKey(med.icon),
                color: taken ? AppColors.success : medColor,
                size: 42,
                iconSize: 22,
                filled: false,
              ),
              const SizedBox(width: 14),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            med.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.35,
                              color: taken
                                  ? AppColors.textSecondary(isDark)
                                  : AppColors.textPrimary(isDark),
                              decoration:
                                  taken ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        if (med.purpose.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          StatusBadge(
                            label: med.purpose,
                            variant: BadgeVariant.custom,
                            customColor: medColor,
                            fontSize: 10.5,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (med.dosage.isNotEmpty) med.dosage,
                        formatTime12(log.scheduledTime),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: AppColors.textSecondary(isDark),
                      ),
                    ),
                    if (taken &&
                        log.takenAt != null &&
                        log.takenAt!.length >= 16) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Logged at ${formatTime12(log.takenAt!.substring(11, 16))}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Native iOS Circular Check Toggle
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleTaken(log),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: taken
                        ? const Icon(
                            CupertinoIcons.checkmark_circle_fill,
                            key: ValueKey('taken'),
                            size: 30,
                            color: AppColors.success,
                          )
                        : Icon(
                            CupertinoIcons.circle,
                            key: const ValueKey('pending'),
                            size: 30,
                            color: isDark
                                ? AppColors.darkTextTertiary
                                : AppColors.lightBorder,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
