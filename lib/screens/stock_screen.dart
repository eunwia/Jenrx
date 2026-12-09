import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'medicine_kit_screen.dart';

class StockScreen extends StatelessWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final kitKey = GlobalKey<MedicineKitScreenState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kit & Stocks'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: () => kitKey.currentState?.addStock(),
            child: const Icon(
              CupertinoIcons.add,
              color: AppColors.teal,
              size: 24,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 44),
        child: MedicineKitScreen(
          key: kitKey,
          isStandalone: true,
        ),
      ),
    );
  }
}
