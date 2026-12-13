import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';
import '../widgets/custom_bottom_sheet.dart';
import '../widgets/empty_state.dart';

class BpScreen extends StatefulWidget {
  final VoidCallback? onOpenSettings;
  const BpScreen({super.key, this.onOpenSettings});

  @override
  State<BpScreen> createState() => _BpScreenState();
}

class _BpScreenState extends State<BpScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final logs = await DatabaseHelper.instance.getRecentBp(limit: 30);
    if (!mounted) return;
    setState(() {
      _logs = logs;
      _loading = false;
    });
  }

  String _category(int sys, int dia) {
    if (sys >= 140 || dia >= 90) return 'High';
    if (sys >= 130 || dia >= 80) return 'Elevated';
    return 'Normal';
  }

  String _categoryLabel(String cat) => switch (cat) {
        'High' => AppStrings.t('bp_high'),
        'Elevated' => AppStrings.t('bp_elevated'),
        _ => AppStrings.t('bp_normal'),
      };

  BadgeVariant _catVariant(String cat) => switch (cat) {
        'High' => BadgeVariant.danger,
        'Elevated' => BadgeVariant.warning,
        _ => BadgeVariant.success,
      };

  Color _catColor(String cat) => switch (cat) {
        'High' => AppColors.danger,
        'Elevated' => AppColors.warning,
        _ => AppColors.success,
      };

  Future<void> _addReading() async {
    final sysCtrl = TextEditingController();
    final diaCtrl = TextEditingController();
    final pulseCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => CustomBottomSheet(
        title: AppStrings.t('log_blood_pressure'),
        subtitle: AppStrings.t('bp_enter_values'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: sysCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Systolic',
                      hintText: '120',
                      suffixText: 'mmHg',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: diaCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Diastolic',
                      hintText: '80',
                      suffixText: 'mmHg',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pulseCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Heart Rate (optional)',
                hintText: '72',
                suffixText: 'BPM',
                prefixIcon: Icon(
                  CupertinoIcons.heart_fill,
                  color: AppColors.healthPink,
                  size: 19,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'e.g. Morning rest, before meds',
                prefixIcon: Icon(CupertinoIcons.doc_text, size: 19),
              ),
            ),
            const SizedBox(height: 22),
            CupertinoButton(
              color: AppColors.healthPink,
              borderRadius: BorderRadius.circular(14),
              padding: const EdgeInsets.symmetric(vertical: 15),
              onPressed: () async {
                final sys = int.tryParse(sysCtrl.text);
                final dia = int.tryParse(diaCtrl.text);
                if (sys == null || dia == null) return;
                final pulse = int.tryParse(pulseCtrl.text);
                final note =
                    noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim();
                final now = DateTime.now();
                final db = DatabaseHelper.instance;
                await db.insertBp(
                  db.formatDate(now),
                  '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                  sys,
                  dia,
                  pulse,
                  note,
                );
                if (bottomSheetContext.mounted) {
                  Navigator.pop(bottomSheetContext);
                }
                if (mounted) _load();
              },
              child: Text(
                AppStrings.t('save_reading'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _viewDetail(Map<String, dynamic> row) async {
    final sysCtrl = TextEditingController(text: row['systolic'].toString());
    final diaCtrl = TextEditingController(text: row['diastolic'].toString());
    final pulseCtrl = TextEditingController(text: row['pulse']?.toString() ?? '');
    final noteCtrl = TextEditingController(text: row['note'] ?? '');

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => CustomBottomSheet(
        title: AppStrings.t('edit_reading'),
        subtitle:
            '${formatDateReadable(row['log_date'])} · ${formatTime12(row['log_time'])}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: sysCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Systolic',
                      suffixText: 'mmHg',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: diaCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Diastolic',
                      suffixText: 'mmHg',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pulseCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Heart Rate (optional)',
                suffixText: 'BPM',
                prefixIcon: Icon(
                  CupertinoIcons.heart_fill,
                  color: AppColors.healthPink,
                  size: 19,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                prefixIcon: Icon(CupertinoIcons.doc_text, size: 19),
              ),
            ),
            const SizedBox(height: 22),
            CupertinoButton(
              color: AppColors.healthPink,
              borderRadius: BorderRadius.circular(14),
              padding: const EdgeInsets.symmetric(vertical: 15),
              onPressed: () async {
                final sys = int.tryParse(sysCtrl.text);
                final dia = int.tryParse(diaCtrl.text);
                if (sys == null || dia == null) return;
                final pulse = int.tryParse(pulseCtrl.text);
                final note =
                    noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim();
                await DatabaseHelper.instance.updateBp(
                  row['id'] as int,
                  sys,
                  dia,
                  pulse,
                  note,
                );
                if (bottomSheetContext.mounted) {
                  Navigator.pop(bottomSheetContext);
                }
                if (mounted) _load();
              },
              child: const Text(
                'Update Reading',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 10),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 12),
              onPressed: () async {
                final confirm = await showIosConfirmDialog(
                  context: bottomSheetContext,
                  title: 'Delete Reading?',
                  message:
                      'Are you sure you want to remove this blood pressure reading?',
                  confirmLabel: 'Delete',
                );
                if (confirm) {
                  await DatabaseHelper.instance.deleteBp(row['id'] as int);
                  if (bottomSheetContext.mounted) {
                    Navigator.pop(bottomSheetContext);
                  }
                  if (mounted) _load();
                }
              },
              child: const Text(
                'Delete Reading',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
        ),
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
          CupertinoSliverRefreshControl(onRefresh: _load),
          SliverToBoxAdapter(
            child: IosLargeTitleBar(
              title: AppStrings.t('vitals'),
              kicker: dateKicker,
              actions: [
                IosNavIconButton(
                  icon: CupertinoIcons.add,
                  color: AppColors.healthPink,
                  tooltip: AppStrings.t('log_blood_pressure'),
                  onPressed: _addReading,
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
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeroCard(isDark),
                  const SizedBox(height: 18),
                  if (_logs.isEmpty)
                    AppCard(
                      child: EmptyStateView(
                        icon: CupertinoIcons.heart_fill,
                        accentColor: AppColors.healthPink,
                        title: AppStrings.t('no_bp_yet'),
                        description: AppStrings.t('no_bp_desc'),
                        actionLabel: AppStrings.t('log_first_reading'),
                        onAction: _addReading,
                      ),
                    )
                  else
                    InsetGroupedSection(
                      title: '${AppStrings.t('recent_readings')} (${_logs.length})',
                      margin: EdgeInsets.zero,
                      dividerIndent: 62,
                      children:
                          _logs.map((row) => _buildReadingRow(row, isDark)).toList(),
                    ),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(bool isDark) {
    if (_logs.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const IosIconBadge(
              icon: CupertinoIcons.heart_fill,
              color: AppColors.healthPink,
              size: 46,
              iconSize: 24,
              filled: false,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.t('blood_pressure'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.healthPink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppStrings.t('tap_plus_bp'),
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final latest = _logs.first;
    final sys = latest['systolic'] as int;
    final dia = latest['diastolic'] as int;
    final cat = _category(sys, dia);
    final pulse = latest['pulse'] as int?;
    final trendLogs = _logs.take(7).toList().reversed.toList();

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.heart_fill,
                size: 16,
                color: AppColors.healthPink,
              ),
              const SizedBox(width: 6),
              Text(
                AppStrings.t('blood_pressure'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: AppColors.healthPink,
                ),
              ),
              const Spacer(),
              StatusBadge(
                label: _categoryLabel(cat),
                variant: _catVariant(cat),
                fontSize: 11.5,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$sys/$dia',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: AppColors.textPrimary(isDark),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'mmHg',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary(isDark),
                ),
              ),
              const Spacer(),
              if (pulse != null)
                StatusBadge(
                  label: '$pulse BPM',
                  icon: CupertinoIcons.heart_fill,
                  variant: BadgeVariant.custom,
                  customColor: AppColors.healthPink,
                  fontSize: 12,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Latest · ${formatDateReadable(latest['log_date'])} at ${formatTime12(latest['log_time'])}',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textTertiary(isDark),
            ),
          ),
          if (trendLogs.length >= 2) ...[
            const SizedBox(height: 16),
            _buildMiniTrendBars(trendLogs, isDark),
          ],
        ],
      ),
    );
  }

  /// Apple Health-style vertical range bars for recent systolic/diastolic readings.
  Widget _buildMiniTrendBars(List<Map<String, dynamic>> items, bool isDark) {
    const minVal = 50.0;
    const maxVal = 180.0;
    const chartHeight = 56.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceSubtle : AppColors.lightBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: items.map((row) {
          final sys = (row['systolic'] as int).toDouble().clamp(minVal, maxVal);
          final dia = (row['diastolic'] as int).toDouble().clamp(minVal, maxVal);
          final catColor = _catColor(_category(sys.round(), dia.round()));
          final bottomFrac = (dia - minVal) / (maxVal - minVal);
          final topFrac = (sys - minVal) / (maxVal - minVal);
          final barHeight = ((topFrac - bottomFrac) * chartHeight).clamp(8.0, chartHeight);
          final bottomOffset = (bottomFrac * chartHeight).clamp(0.0, chartHeight - barHeight);

          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: chartHeight,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned(
                        bottom: bottomOffset,
                        child: Container(
                          width: 10,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: catColor,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${sys.round()}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildReadingRow(Map<String, dynamic> row, bool isDark) {
    final sys = row['systolic'] as int;
    final dia = row['diastolic'] as int;
    final cat = _category(sys, dia);
    final note = row['note'] as String?;
    final pulse = row['pulse'] as int?;
    final catColor = _catColor(cat);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor:
            (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        onTap: () => _viewDetail(row),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              IosIconBadge(
                icon: CupertinoIcons.heart_fill,
                color: catColor,
                size: 36,
                iconSize: 18,
                filled: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '$sys/$dia',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'mmHg',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary(isDark),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: cat,
                          variant: _catVariant(cat),
                          fontSize: 10.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                        ),
                        if (pulse != null) ...[
                          const Spacer(),
                          const Icon(
                            CupertinoIcons.heart_fill,
                            color: AppColors.healthPink,
                            size: 12,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$pulse',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${formatDateReadable(row['log_date'])} · ${formatTime12(row['log_time'])}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary(isDark),
                      ),
                    ),
                    if (note != null && note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_forward,
                size: 15,
                color: AppColors.textTertiary(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
