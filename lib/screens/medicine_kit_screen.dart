import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/medication.dart';
import '../theme/app_theme.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';
import '../widgets/custom_bottom_sheet.dart';
import '../widgets/empty_state.dart';

class MedicineKitScreen extends StatefulWidget {
  final bool isStandalone;
  const MedicineKitScreen({super.key, this.isStandalone = false});

  @override
  State<MedicineKitScreen> createState() => MedicineKitScreenState();
}

class MedicineKitScreenState extends State<MedicineKitScreen> {
  List<Map<String, dynamic>> _stock = [];
  List<Medication> _meds = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final db = DatabaseHelper.instance;
    final stock = await db.getStock();
    final meds = await db.getActiveMedications();
    if (!mounted) return;
    setState(() {
      _stock = stock;
      _meds = meds;
      _loading = false;
    });
  }

  Medication? _linkedMed(Map<String, dynamic> item) {
    final medId = item['medication_id'];
    if (medId == null) return null;
    for (final m in _meds) {
      if (m.id == medId) return m;
    }
    return null;
  }

  DateTime? _runOutDate(Map<String, dynamic> item) {
    final med = _linkedMed(item);
    if (med == null || med.timeList.isEmpty) return null;
    final bought = DateTime.parse(item['date_bought']);
    final daysLeft = (item['quantity'] as int) / med.timeList.length;
    return bought.add(Duration(days: daysLeft.floor()));
  }

  double? _fractionLeft(Map<String, dynamic> item) {
    final med = _linkedMed(item);
    if (med == null || med.timeList.isEmpty) return null;
    final bought = DateTime.parse(item['date_bought']);
    final totalDays = (item['quantity'] as int) / med.timeList.length;
    final daysPassed = DateTime.now().difference(bought).inDays;
    final fraction = 1 - (daysPassed / totalDays);
    return fraction.clamp(0.0, 1.0);
  }

  Future<void> addStock() async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'tablets');
    Medication? linked;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) => CustomBottomSheet(
          title: 'Log New Purchase',
          subtitle: 'Add medicines or supplies to your kit',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<Medication?>(
                isExpanded: true,
                initialValue: linked,
                decoration: const InputDecoration(
                  labelText: 'Link Scheduled Medication',
                  prefixIcon: Icon(CupertinoIcons.link, size: 19),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('None / General item',
                        overflow: TextOverflow.ellipsis),
                  ),
                  ..._meds.map((m) => DropdownMenuItem(
                        value: m,
                        child: Text(m.name, overflow: TextOverflow.ellipsis),
                      )),
                ],
                onChanged: (v) => setSheetState(() {
                  linked = v;
                  if (v != null) nameCtrl.text = v.name;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(fontSize: 15),
                decoration: const InputDecoration(
                  labelText: 'Medicine Name *',
                  hintText: 'e.g. Paracetamol, Metformin',
                  prefixIcon: Icon(CupertinoIcons.capsule, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 15),
                      decoration: const InputDecoration(
                        labelText: 'Quantity *',
                        hintText: '30',
                        prefixIcon: Icon(CupertinoIcons.number, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: unitCtrl,
                      style: const TextStyle(fontSize: 15),
                      decoration: const InputDecoration(
                        labelText: 'Unit',
                        hintText: 'tablets, ml',
                        prefixIcon: Icon(CupertinoIcons.tag, size: 18),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              CupertinoButton(
                color: AppColors.teal,
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 15),
                onPressed: () async {
                  final qty = int.tryParse(qtyCtrl.text);
                  if (nameCtrl.text.trim().isEmpty || qty == null) return;
                  final db = DatabaseHelper.instance;
                  await db.insertStock(
                    nameCtrl.text.trim(),
                    qty,
                    unitCtrl.text.trim(),
                    db.formatDate(DateTime.now()),
                    linked?.id,
                  );
                  if (bottomSheetContext.mounted) {
                    Navigator.pop(bottomSheetContext);
                  }
                  if (mounted) load();
                },
                child: const Text(
                  'Save to Kit',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CupertinoActivityIndicator(radius: 13)),
      );
    }

    final lowStockItems = _stock.where((item) {
      final runOut = _runOutDate(item);
      return runOut != null && runOut.difference(DateTime.now()).inDays <= 5;
    }).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Apple Health Inventory Summary Card
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                IosIconBadge(
                  icon: CupertinoIcons.cube_box_fill,
                  color: lowStockItems > 0 ? AppColors.warning : AppColors.teal,
                  size: 48,
                  iconSize: 24,
                  filled: false,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_stock.length} ${_stock.length == 1 ? 'item' : 'items'} in kit',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lowStockItems > 0
                            ? '$lowStockItems running low within 5 days'
                            : 'All tracked supplies are well stocked',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: lowStockItems > 0
                              ? AppColors.warning
                              : AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_stock.isEmpty)
            AppCard(
              child: EmptyStateView(
                icon: CupertinoIcons.cube_box,
                accentColor: AppColors.teal,
                title: 'Medicine Kit is Empty',
                description:
                    'Log your purchased bottles and strips to automatically estimate run-out dates.',
                actionLabel: 'Log First Purchase',
                onAction: addStock,
              ),
            )
          else
            InsetGroupedSection(
              title: 'Tracked Supplies',
              margin: EdgeInsets.zero,
              dividerIndent: 66,
              children: _stock.map((item) {
                final runOut = _runOutDate(item);
                final fraction = _fractionLeft(item);
                final isLow = runOut != null &&
                    runOut.difference(DateTime.now()).inDays <= 5;
                final accent = isLow ? AppColors.warning : AppColors.teal;

                return Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IosIconBadge(
                        icon: CupertinoIcons.capsule_fill,
                        color: accent,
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
                              children: [
                                Expanded(
                                  child: Text(
                                    item['name'],
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.3,
                                      color: AppColors.textPrimary(isDark),
                                    ),
                                  ),
                                ),
                                if (isLow)
                                  const StatusBadge(
                                    label: 'Low',
                                    variant: BadgeVariant.warning,
                                    fontSize: 10.5,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item['quantity']} ${item['unit']} · Bought ${formatDateReadable(item['date_bought'])}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary(isDark),
                              ),
                            ),
                            if (fraction != null && runOut != null) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: fraction,
                                  minHeight: 5,
                                  backgroundColor: isDark
                                      ? AppColors.darkSurfaceSubtle
                                      : AppColors.lightBackground,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(accent),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Est. runs out ${formatDateReadable(DatabaseHelper.instance.formatDate(runOut))}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight:
                                      isLow ? FontWeight.w600 : FontWeight.w400,
                                  color: isLow
                                      ? AppColors.warning
                                      : AppColors.textTertiary(isDark),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: const EdgeInsets.all(6),
                        minimumSize: const Size(32, 32),
                        onPressed: () async {
                          final confirm = await showIosConfirmDialog(
                            context: context,
                            title: 'Remove from Kit?',
                            message:
                                'Remove ${item['name']} from your medicine stock?',
                            confirmLabel: 'Remove',
                          );
                          if (confirm) {
                            await DatabaseHelper.instance
                                .deleteStock(item['id'] as int);
                            load();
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
        ],
      ),
    );
  }
}
