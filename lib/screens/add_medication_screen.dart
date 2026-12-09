import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/database_helper.dart';
import '../models/medication.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/status_badge.dart';

class AddMedicationScreen extends StatefulWidget {
  final Medication? existing;
  const AddMedicationScreen({super.key, this.existing});

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _purposeController = TextEditingController();

  final List<String> _selectedTimes = [];
  bool _everyDay = true;
  final Set<int> _selectedDays = {};
  String _selectedIcon = 'pill';
  String _selectedColor = albumColorHex[0];

  final List<String> _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final med = widget.existing;
    if (med != null) {
      _nameController.text = med.name;
      _dosageController.text = med.dosage;
      _purposeController.text = med.purpose;
      _selectedTimes.addAll(med.timeList);
      _selectedIcon = med.icon;
      _selectedColor = med.color;
      if (med.frequency != 'daily') {
        _everyDay = false;
        _selectedDays.addAll(med.frequency.split(',').map(int.parse));
      }
    } else {
      _selectedTimes.add('08:00');
    }
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    DateTime temp = DateTime(now.year, now.month, now.day, 8, 0);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showCupertinoModalPopup(
      context: context,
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
                    child: const Text(
                      'Add Time',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () {
                      final formatted =
                          '${temp.hour.toString().padLeft(2, '0')}:${temp.minute.toString().padLeft(2, '0')}';
                      if (!_selectedTimes.contains(formatted)) {
                        setState(() {
                          _selectedTimes.add(formatted);
                          _selectedTimes.sort();
                        });
                      }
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTimes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please add at least one reminder time.'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }
    if (!_everyDay && _selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pick at least one day, or turn on Every Day.'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final frequency =
        _everyDay ? 'daily' : (_selectedDays.toList()..sort()).join(',');
    final isEditing = widget.existing != null;

    final med = Medication(
      id: isEditing ? widget.existing!.id : null,
      name: _nameController.text.trim(),
      dosage: _dosageController.text.trim(),
      times: _selectedTimes.join(','),
      frequency: frequency,
      icon: _selectedIcon,
      purpose: _purposeController.text.trim(),
      color: _selectedColor,
    );

    if (isEditing) {
      await NotificationService.cancelForMedication(widget.existing!);
      await DatabaseHelper.instance.updateMedication(med);
      await NotificationService.scheduleForMedication(med);
    } else {
      final id = await DatabaseHelper.instance.insertMedication(med);
      await NotificationService.scheduleForMedication(
        Medication(
          id: id,
          name: med.name,
          dosage: med.dosage,
          times: med.times,
          frequency: med.frequency,
          icon: med.icon,
          purpose: med.purpose,
          color: med.color,
        ),
      );
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final confirm = await showIosConfirmDialog(
      context: context,
      title: 'Archive Medication?',
      message:
          'This medication will be archived. Past dose history and compliance logs will be preserved.',
      confirmLabel: 'Archive',
    );

    if (confirm && mounted) {
      await NotificationService.cancelForMedication(widget.existing!);
      await DatabaseHelper.instance.archiveMedication(widget.existing!.id!);
      if (!mounted) return;
      Navigator.pop(context, true);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chosenColor = colorFromHex(_selectedColor);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Medication' : 'New Medication'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: _save,
            child: Text(
              'Save',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.primaryDark : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 44),
          children: [
            // Live Preview Card
            _buildLivePreview(chosenColor, isDark),
            const SizedBox(height: 16),

            // Details Section
            InsetGroupedSection(
              title: 'Medication Details',
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(isDark),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Medicine Name *',
                          hintText: 'e.g. Amlodipine, Vitamin C',
                          prefixIcon:
                              Icon(iconForKey(_selectedIcon), color: chosenColor),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Please enter medicine name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _dosageController,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textPrimary(isDark),
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Dosage / Strength',
                          hintText: 'e.g. 500 mg, 1 Tablet, 5 ml',
                          prefixIcon: Icon(CupertinoIcons.gauge, size: 19),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _purposeController,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textPrimary(isDark),
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Purpose / Tag (optional)',
                          hintText: 'e.g. Blood Pressure, Morning',
                          prefixIcon: Icon(CupertinoIcons.tag, size: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Appearance Section
            InsetGroupedSection(
              title: 'Icon & Color',
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: medIconOptions.entries.map((entry) {
                          final selected = _selectedIcon == entry.key;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedIcon = entry.key);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: selected
                                    ? chosenColor
                                    : chosenColor.withValues(
                                        alpha: isDark ? 0.18 : 0.11,
                                      ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                entry.value,
                                color: selected ? Colors.white : chosenColor,
                                size: 22,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: albumColorHex.map((hex) {
                          final selected = hex == _selectedColor;
                          final swatchColor = colorFromHex(hex);
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedColor = hex);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: swatchColor,
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(
                                      CupertinoIcons.checkmark_alt,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Schedule Section
            InsetGroupedSection(
              title: 'Schedule & Reminders',
              dividerIndent: 16,
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Reminder Times',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(32, 32),
                            onPressed: _pickTime,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.add_circled_solid,
                                  size: 18,
                                  color: isDark
                                      ? AppColors.primaryDark
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Add Time',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.primaryDark
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedTimes.map((t) {
                          return Container(
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            decoration: BoxDecoration(
                              color: (isDark
                                      ? AppColors.primaryDark
                                      : AppColors.primary)
                                  .withValues(alpha: isDark ? 0.2 : 0.11),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatTime12(t),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                    color: isDark
                                        ? AppColors.primaryDark
                                        : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedTimes.remove(t)),
                                  child: Icon(
                                    CupertinoIcons.xmark_circle_fill,
                                    size: 17,
                                    color: isDark
                                        ? AppColors.primaryDark
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Every Day',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textPrimary(isDark),
                                  ),
                                ),
                                Text(
                                  _everyDay
                                      ? 'Repeats daily'
                                      : 'Selected days of the week',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CupertinoSwitch(
                            value: _everyDay,
                            activeTrackColor: AppColors.success,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() => _everyDay = v);
                            },
                          ),
                        ],
                      ),
                      if (!_everyDay) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(7, (i) {
                            final dayNum = i + 1;
                            final selected = _selectedDays.contains(dayNum);
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (selected) {
                                    _selectedDays.remove(dayNum);
                                  } else {
                                    _selectedDays.add(dayNum);
                                  }
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (isDark
                                          ? AppColors.primaryDark
                                          : AppColors.primary)
                                      : (isDark
                                          ? AppColors.darkSurfaceSubtle
                                          : AppColors.lightBackground),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    _dayLabels[i],
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? Colors.white
                                          : AppColors.textSecondary(isDark),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            CupertinoButton(
              color: isDark ? AppColors.primaryDark : AppColors.primary,
              borderRadius: BorderRadius.circular(14),
              padding: const EdgeInsets.symmetric(vertical: 15),
              onPressed: _save,
              child: Text(
                isEditing ? 'Save Changes' : 'Add Medication',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),

            if (isEditing) ...[
              const SizedBox(height: 10),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 12),
                onPressed: _delete,
                child: const Text(
                  'Archive Medication',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLivePreview(Color chosenColor, bool isDark) {
    final name = _nameController.text.trim().isEmpty
        ? 'Medication Name'
        : _nameController.text.trim();
    final dosage = _dosageController.text.trim().isEmpty
        ? 'Dosage · ${_selectedTimes.isNotEmpty ? formatTime12(_selectedTimes.first) : '8:00 AM'}'
        : '${_dosageController.text.trim()}${_selectedTimes.isNotEmpty ? ' · ${formatTime12(_selectedTimes.first)}' : ''}';
    final purpose = _purposeController.text.trim();

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IosIconBadge(
            icon: iconForKey(_selectedIcon),
            color: chosenColor,
            size: 44,
            iconSize: 23,
            filled: false,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                    ),
                    if (purpose.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      StatusBadge(
                        label: purpose,
                        variant: BadgeVariant.custom,
                        customColor: chosenColor,
                        fontSize: 10.5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  dosage,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            CupertinoIcons.circle,
            size: 28,
            color: isDark ? AppColors.darkTextTertiary : AppColors.lightBorder,
          ),
        ],
      ),
    );
  }
}
