import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/database_helper.dart';
import '../models/medication.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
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
  String _filter = 'all'; // 'all' | 'low'

  static const _quickUnits = ['tablets', 'capsules', 'ml', 'strips', 'sachets'];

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

  int? _daysRemaining(Map<String, dynamic> item) {
    final runOut = _runOutDate(item);
    if (runOut == null) return null;
    return runOut.difference(DateTime.now()).inDays;
  }

  double? _fractionLeft(Map<String, dynamic> item) {
    final med = _linkedMed(item);
    if (med == null || med.timeList.isEmpty) return null;
    final bought = DateTime.parse(item['date_bought']);
    final totalDays = (item['quantity'] as int) / med.timeList.length;
    if (totalDays <= 0) return 0.0;
    final daysPassed = DateTime.now().difference(bought).inDays;
    final fraction = 1 - (daysPassed / totalDays);
    return fraction.clamp(0.0, 1.0);
  }

  bool _isLow(Map<String, dynamic> item) {
    final days = _daysRemaining(item);
    if (days != null) return days <= 5;
    return (item['quantity'] as int) <= 5;
  }

  Future<void> addStock() async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'tablets');
    Medication? linked;
    String? nameError;
    String? qtyError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;
          return CustomBottomSheet(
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
                    if (v != null) {
                      nameCtrl.text = v.name;
                      nameError = null;
                    }
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(fontSize: 15),
                  onChanged: (_) {
                    if (nameError != null) setSheetState(() => nameError = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Medicine Name *',
                    hintText: 'e.g. Paracetamol, Metformin',
                    errorText: nameError,
                    prefixIcon: const Icon(CupertinoIcons.capsule, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 15),
                        onChanged: (_) {
                          if (qtyError != null) {
                            setSheetState(() => qtyError = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: 'Quantity *',
                          hintText: '30',
                          errorText: qtyError,
                          prefixIcon: const Icon(CupertinoIcons.number, size: 18),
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _quickUnits.map((u) {
                    final selected = unitCtrl.text.trim().toLowerCase() == u;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setSheetState(() => unitCtrl.text = u);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.teal.withValues(alpha: 0.16)
                              : (isDark
                                  ? AppColors.darkSurfaceSubtle
                                  : AppColors.lightBackground),
                          borderRadius: BorderRadius.circular(100),
                          border: selected
                              ? Border.all(
                                  color: AppColors.teal.withValues(alpha: 0.5),
                                )
                              : null,
                        ),
                        child: Text(
                          u,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected
                                ? AppColors.teal
                                : AppColors.textSecondary(isDark),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                CupertinoButton(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final qty = int.tryParse(qtyCtrl.text.trim());
                    if (name.isEmpty || qty == null || qty <= 0) {
                      HapticFeedback.heavyImpact();
                      setSheetState(() {
                        nameError =
                            name.isEmpty ? 'Medicine name is required' : null;
                        qtyError = (qty == null || qty <= 0)
                            ? 'Enter a valid quantity'
                            : null;
                      });
                      return;
                    }
                    final db = DatabaseHelper.instance;
                    await db.insertStock(
                      name,
                      qty,
                      unitCtrl.text.trim().isEmpty
                          ? 'tablets'
                          : unitCtrl.text.trim(),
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
          );
        },
      ),
    );
  }

  Future<void> _restockItem(Map<String, dynamic> item) async {
    int qty = item['quantity'] as int;
    final unit = (item['unit'] as String?) ?? 'tablets';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setSheetState) {
          final isDark = Theme.of(modalCtx).brightness == Brightness.dark;
          return CustomBottomSheet(
            title: item['name'] as String,
            subtitle: 'Update quantity or restock supply',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceSubtle
                        : AppColors.lightBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        color: AppColors.card(isDark),
                        borderRadius: BorderRadius.circular(12),
                        onPressed: qty > 0
                            ? () {
                                HapticFeedback.selectionClick();
                                setSheetState(() => qty--);
                              }
                            : null,
                        child: Icon(
                          CupertinoIcons.minus,
                          color: AppColors.textPrimary(isDark),
                          size: 20,
                        ),
                      ),
                      Column(
                        children: [
                          Text(
                            '$qty',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          Text(
                            unit,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        color: AppColors.card(isDark),
                        borderRadius: BorderRadius.circular(12),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => qty++);
                        },
                        child: Icon(
                          CupertinoIcons.plus,
                          color: AppColors.textPrimary(isDark),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [10, 30, 60].map((add) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: add == 60 ? 0 : 8),
                        child: CupertinoButton(
                          color: AppColors.teal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          minimumSize: const Size(36, 36),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setSheetState(() => qty += add);
                          },
                          child: Text(
                            '+$add',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                CupertinoButton(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: () async {
                    await DatabaseHelper.instance
                        .updateStockQuantity(item['id'] as int, qty);
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    if (mounted) load();
                  },
                  child: const Text(
                    'Save Quantity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onPressed: () async {
                    final confirm = await showIosConfirmDialog(
                      context: sheetCtx,
                      title: 'Remove from Kit?',
                      message:
                          'Remove ${item['name']} from your medicine stock?',
                      confirmLabel: 'Remove',
                    );
                    if (confirm) {
                      await DatabaseHelper.instance
                          .deleteStock(item['id'] as int);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (mounted) load();
                    }
                  },
                  child: const Text(
                    'Remove Item',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatTile({
    required String value,
    required String label,
    required Color color,
    required bool isDark,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceSubtle
              : AppColors.lightBackground,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockRow(Map<String, dynamic> item, bool isDark) {
    final med = _linkedMed(item);
    final runOut = _runOutDate(item);
    final days = _daysRemaining(item);
    final fraction = _fractionLeft(item);
    final low = _isLow(item);
    final medColor = med != null ? colorFromHex(med.color) : AppColors.teal;
    final accent = low ? AppColors.warning : medColor;

    String? badgeLabel;
    if (days != null) {
      badgeLabel = days <= 0 ? 'Refill now' : '${days}d left';
    } else if (low) {
      badgeLabel = 'Low';
    }

    return Dismissible(
      key: ValueKey('stock_${item['id']}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Remove',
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
        title: 'Remove from Kit?',
        message: 'Remove ${item['name']} from your medicine stock?',
        confirmLabel: 'Remove',
      ),
      onDismissed: (_) async {
        await DatabaseHelper.instance.deleteStock(item['id'] as int);
        load();
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          highlightColor:
              (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
          onTap: () => _restockItem(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IosIconBadge(
                  icon: med != null
                      ? iconForKey(med.icon)
                      : CupertinoIcons.capsule_fill,
                  color: accent,
                  size: 42,
                  iconSize: 21,
                  filled: false,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['name'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                          ),
                          if (badgeLabel != null) ...[
                            const SizedBox(width: 8),
                            StatusBadge(
                              label: badgeLabel,
                              variant: low
                                  ? (days != null && days <= 0
                                      ? BadgeVariant.danger
                                      : BadgeVariant.warning)
                                  : BadgeVariant.custom,
                              customColor: low ? null : accent,
                              fontSize: 11,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item['quantity']} ${item['unit']} · Bought ${formatDateReadable(item['date_bought'])}',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                      if (fraction != null && runOut != null) ...[
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: LinearProgressIndicator(
                            value: fraction,
                            minHeight: 6,
                            backgroundColor: isDark
                                ? AppColors.darkSurfaceSubtle
                                : AppColors.lightBackground,
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Est. runs out ${formatDateReadable(DatabaseHelper.instance.formatDate(runOut))}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                low ? FontWeight.w600 : FontWeight.w400,
                            color: low
                                ? AppColors.warning
                                : AppColors.textTertiary(isDark),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 11),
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

    final lowCount = _stock.where(_isLow).length;
    final okCount = _stock.length - lowCount;
    final displayed =
        _filter == 'low' ? _stock.where(_isLow).toList() : _stock;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Apple Health Inventory Overview Card
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.cube_box_fill,
                      size: 16,
                      color: lowCount > 0 ? AppColors.warning : AppColors.teal,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Medicine Inventory',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color:
                            lowCount > 0 ? AppColors.warning : AppColors.teal,
                      ),
                    ),
                    const Spacer(),
                    if (lowCount > 0)
                      StatusBadge(
                        label: '$lowCount Refill Soon',
                        variant: BadgeVariant.warning,
                        fontSize: 11,
                      )
                    else if (_stock.isNotEmpty)
                      const StatusBadge(
                        label: 'All Stocked',
                        icon: CupertinoIcons.checkmark_alt,
                        variant: BadgeVariant.success,
                        fontSize: 11,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _buildStatTile(
                      value: '${_stock.length}',
                      label: 'Total Items',
                      color: AppColors.textPrimary(isDark),
                      isDark: isDark,
                    ),
                    const SizedBox(width: 10),
                    _buildStatTile(
                      value: '$okCount',
                      label: 'Well Stocked',
                      color: AppColors.success,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 10),
                    _buildStatTile(
                      value: '$lowCount',
                      label: 'Running Low',
                      color: lowCount > 0
                          ? AppColors.warning
                          : AppColors.textTertiary(isDark),
                      isDark: isDark,
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_stock.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<String>(
                groupValue: _filter,
                backgroundColor:
                    isDark ? AppColors.darkCard : const Color(0xFFE5E5EA),
                thumbColor:
                    isDark ? AppColors.darkSurfaceSubtle : Colors.white,
                children: {
                  'all': Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'All (${_stock.length})',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: _filter == 'all'
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                  ),
                  'low': Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'Running Low ($lowCount)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: _filter == 'low'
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
          ],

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
          else if (displayed.isEmpty)
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
              child: Column(
                children: [
                  const Icon(
                    CupertinoIcons.checkmark_seal_fill,
                    size: 36,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'All supplies are well stocked',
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
              title: _filter == 'low' ? 'Needs Refill' : 'Tracked Supplies',
              footnote: 'Tap any item to restock · Swipe left to remove',
              margin: EdgeInsets.zero,
              dividerIndent: 68,
              children:
                  displayed.map((item) => _buildStockRow(item, isDark)).toList(),
            ),
        ],
      ),
    );
  }
}
