import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/medication.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';
import '../widgets/empty_state.dart';
import 'add_medication_screen.dart';

class ManageMedicationsScreen extends StatefulWidget {
  const ManageMedicationsScreen({super.key});

  @override
  State<ManageMedicationsScreen> createState() =>
      _ManageMedicationsScreenState();
}

class _ManageMedicationsScreenState extends State<ManageMedicationsScreen> {
  List<Medication> _meds = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meds = await DatabaseHelper.instance.getActiveMedications();
    if (!mounted) return;
    setState(() {
      _meds = meds;
      _loading = false;
    });
  }

  Future<void> _archive(Medication med) async {
    await NotificationService.cancelForMedication(med);
    await DatabaseHelper.instance.archiveMedication(med.id!);
    _load();
  }

  Future<void> _openAdd([Medication? existing]) async {
    final result = await pushIos<bool>(
      context,
      AddMedicationScreen(existing: existing),
    );
    if (result == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medications'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: () => _openAdd(),
            child: Icon(
              CupertinoIcons.add,
              color: isDark ? AppColors.primaryDark : AppColors.primary,
              size: 24,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : _meds.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      AppCard(
                        child: EmptyStateView(
                          icon: CupertinoIcons.capsule_fill,
                          title: 'No Active Medications',
                          description:
                              'Add medications to track dosages, schedules, and reminders.',
                          actionLabel: 'Add Medication',
                          onAction: () => _openAdd(),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 44),
                  children: [
                    InsetGroupedSection(
                      title: 'Active Medications (${_meds.length})',
                      footnote: 'Swipe left on a medication to archive it.',
                      margin: EdgeInsets.zero,
                      dividerIndent: 68,
                      children: _meds.map((med) {
                        final medColor = colorFromHex(med.color);
                        return Dismissible(
                          key: ValueKey(med.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: AppColors.danger,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  'Archive',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Icon(CupertinoIcons.archivebox_fill,
                                    color: Colors.white, size: 19),
                              ],
                            ),
                          ),
                          confirmDismiss: (_) => showIosConfirmDialog(
                            context: context,
                            title: 'Archive Medication?',
                            message:
                                'Remove ${med.name}? All historical logs will be safely preserved.',
                            confirmLabel: 'Archive',
                          ),
                          onDismissed: (_) => _archive(med),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              splashFactory: NoSplash.splashFactory,
                              onTap: () => _openAdd(med),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    IosIconBadge(
                                      icon: iconForKey(med.icon),
                                      color: medColor,
                                      size: 40,
                                      iconSize: 21,
                                      filled: false,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  med.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w600,
                                                    letterSpacing: -0.3,
                                                    color: AppColors
                                                        .textPrimary(isDark),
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
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${med.dosage.isNotEmpty ? '${med.dosage} · ' : ''}${med.frequency == 'daily' ? 'Daily' : 'Custom'} · ${med.timeList.map(formatTime12).join(', ')}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: AppColors.textSecondary(
                                                  isDark),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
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
                        );
                      }).toList(),
                    ),
                  ],
                ),
    );
  }
}
