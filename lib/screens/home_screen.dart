import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/strings.dart';
import '../services/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/ios_components.dart';
import 'dashboard_screen.dart';
import 'calendar_screen.dart';
import 'bp_screen.dart';
import 'album_list_screen.dart';
import 'add_medication_screen.dart';
import 'settings_screen.dart';
import 'stock_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final _dashboardKey = GlobalKey<DashboardScreenState>();

  Future<void> _openAddMedication() async {
    final result = await pushIos<bool>(context, const AddMedicationScreen());
    if (result == true) {
      _dashboardKey.currentState?.refresh();
    }
  }

  Future<void> _openKit() async {
    await pushIos(context, const StockScreen());
    _dashboardKey.currentState?.refresh();
  }

  Future<void> _openSettings() async {
    await pushIos(context, const SettingsScreen());
    _dashboardKey.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;

        final screens = [
          DashboardScreen(
            key: _dashboardKey,
            onAddMedication: _openAddMedication,
            onOpenKit: _openKit,
            onOpenSettings: _openSettings,
          ),
          CalendarScreen(
            onOpenKit: _openKit,
            onOpenSettings: _openSettings,
          ),
          BpScreen(
            onOpenSettings: _openSettings,
          ),
          AlbumListScreen(
            onOpenSettings: _openSettings,
          ),
        ];

        return Scaffold(
          backgroundColor: AppColors.bg(isDark),
          extendBody: true,
          body: IndexedStack(
            index: _currentIndex,
            children: screens,
          ),
          bottomNavigationBar: IosFrostedTabBar(
            currentIndex: _currentIndex,
            centerActionTooltip: AppStrings.t('add_medication'),
            onCenterAction: () {
              HapticFeedback.lightImpact();
              _openAddMedication();
            },
            onTap: (index) {
              if (index != _currentIndex) {
                HapticFeedback.selectionClick();
                setState(() => _currentIndex = index);
                if (index == 0) {
                  _dashboardKey.currentState?.refresh();
                }
              }
            },
            items: [
              IosTabItem(
                icon: CupertinoIcons.heart,
                activeIcon: CupertinoIcons.heart_fill,
                label: AppStrings.t('summary'),
                activeColor: isDark ? AppColors.primaryDark : AppColors.primary,
              ),
              IosTabItem(
                icon: CupertinoIcons.calendar,
                activeIcon: CupertinoIcons.calendar_today,
                label: AppStrings.t('schedule'),
                activeColor: AppColors.info,
              ),
              IosTabItem(
                icon: CupertinoIcons.waveform_path_ecg,
                activeIcon: CupertinoIcons.waveform_path_ecg,
                label: AppStrings.t('vitals'),
                activeColor: AppColors.healthPink,
              ),
              IosTabItem(
                icon: CupertinoIcons.folder,
                activeIcon: CupertinoIcons.folder_fill,
                label: AppStrings.t('records'),
                activeColor: AppColors.teal,
              ),
            ],
          ),
        );
      },
    );
  }
}
