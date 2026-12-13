import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/ios_components.dart';
import '../widgets/custom_bottom_sheet.dart';
import '../widgets/empty_state.dart';
import 'album_detail_screen.dart';

class AlbumListScreen extends StatefulWidget {
  final VoidCallback? onOpenSettings;
  const AlbumListScreen({super.key, this.onOpenSettings});

  @override
  State<AlbumListScreen> createState() => _AlbumListScreenState();
}

class _AlbumListScreenState extends State<AlbumListScreen> {
  List<Map<String, dynamic>> _albums = [];
  Map<int, Map<String, dynamic>> _summaries = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final results = await Future.wait([
      db.getAlbums(),
      db.getAlbumSummaries(),
    ]);
    if (!mounted) return;
    setState(() {
      _albums = results[0] as List<Map<String, dynamic>>;
      _summaries = results[1] as Map<int, Map<String, dynamic>>;
      _loading = false;
    });
  }

  String _albumCountLabel(int subCount, int photoCount) {
    final parts = <String>[];
    if (subCount > 0) {
      parts.add('$subCount album${subCount == 1 ? '' : 's'}');
    }
    if (photoCount > 0) {
      parts.add('$photoCount photo${photoCount == 1 ? '' : 's'}');
    }
    return parts.isEmpty ? 'No photos' : parts.join(' · ');
  }

  Widget _colorPicker(
      String selected, void Function(String) onPick, StateSetter setSheetState,
      bool isDark) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: albumColorHex.map((hex) {
        final isSelected = hex == selected;
        final color = colorFromHex(hex);
        return GestureDetector(
          onTap: () => setSheetState(() => onPick(hex)),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: isSelected
                  ? Border.all(
                      color: isDark ? Colors.white : Colors.black,
                      width: 2.5,
                    )
                  : null,
            ),
            child: isSelected
                ? const Icon(CupertinoIcons.checkmark_alt,
                    color: Colors.white, size: 18)
                : null,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _createAlbum() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedColor = albumColorHex[0];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;
          return CustomBottomSheet(
            title: AppStrings.t('new_record_album'),
            subtitle: 'Organize prescriptions, lab tests & medical photos',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    labelText: 'Album Title *',
                    hintText: 'e.g. Prescriptions, Blood Tests',
                    prefixIcon: Icon(CupertinoIcons.folder, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'e.g. Cardiologist clinic visits 2026',
                    prefixIcon: Icon(CupertinoIcons.doc_text, size: 19),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Accent Color',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 10),
                _colorPicker(selectedColor, (hex) => selectedColor = hex,
                    setSheetState, isDark),
                const SizedBox(height: 22),
                CupertinoButton(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    final db = DatabaseHelper.instance;
                    await db.insertAlbum(
                      titleCtrl.text.trim(),
                      descCtrl.text.trim().isEmpty
                          ? null
                          : descCtrl.text.trim(),
                      db.formatDate(DateTime.now()),
                      selectedColor,
                    );
                    if (bottomSheetContext.mounted) {
                      Navigator.pop(bottomSheetContext);
                    }
                    if (mounted) _load();
                  },
                  child: Text(
                    AppStrings.t('create_album'),
                    style: const TextStyle(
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

  Future<void> _editAlbum(Map<String, dynamic> album) async {
    final titleCtrl = TextEditingController(text: album['title']);
    final descCtrl = TextEditingController(text: album['description'] ?? '');
    String selectedColor = album['color'] ?? albumColorHex[0];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;
          return CustomBottomSheet(
            title: AppStrings.t('edit_album'),
            subtitle: 'Update details or remove album',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    labelText: 'Album Title *',
                    prefixIcon: Icon(CupertinoIcons.folder, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    prefixIcon: Icon(CupertinoIcons.doc_text, size: 19),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Accent Color',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 10),
                _colorPicker(selectedColor, (hex) => selectedColor = hex,
                    setSheetState, isDark),
                const SizedBox(height: 22),
                CupertinoButton(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    await DatabaseHelper.instance.updateAlbum(
                      album['id'] as int,
                      titleCtrl.text.trim(),
                      descCtrl.text.trim().isEmpty
                          ? null
                          : descCtrl.text.trim(),
                      selectedColor,
                    );
                    if (bottomSheetContext.mounted) {
                      Navigator.pop(bottomSheetContext);
                    }
                    if (mounted) _load();
                  },
                  child: Text(
                    AppStrings.t('save_changes'),
                    style: const TextStyle(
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
                      title: 'Delete Album?',
                      message:
                          'This will remove the album, any sub-albums, and all stored photos inside it.',
                      confirmLabel: 'Delete',
                    );
                    if (confirm) {
                      await DatabaseHelper.instance
                          .deleteAlbum(album['id'] as int);
                      if (bottomSheetContext.mounted) {
                        Navigator.pop(bottomSheetContext);
                      }
                      if (mounted) _load();
                    }
                  },
                  child: Text(
                    AppStrings.t('delete_album'),
                    style: const TextStyle(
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

  Widget _buildAlbumCard(Map<String, dynamic> album, bool isDark) {
    final color = colorFromHex(album['color'] ?? '30B0C7');
    final summary = _summaries[album['id'] as int];
    final count = (summary?['count'] as int?) ?? 0;
    final subCount = (summary?['subCount'] as int?) ?? 0;
    final totalItems = count + subCount;
    final cover = summary?['cover'] as String?;
    final hasCover = cover != null && File(cover).existsSync();
    final desc = album['description'] as String?;
    final hasDesc = desc != null && desc.trim().isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await pushIos(context, AlbumDetailScreen(album: album));
        _load();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasCover)
                    Image.file(
                      File(cover),
                      fit: BoxFit.cover,
                      cacheWidth: 400,
                      errorBuilder: (_, _, _) =>
                          _buildFolderPlaceholder(color, isDark),
                    )
                  else
                    _buildFolderPlaceholder(color, isDark),
                  if (hasCover)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.35, 0.75, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.16),
                              Colors.transparent,
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.28),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // Subtle glass 3-dots menu (top-right)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () => _editAlbum(album),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: hasCover
                              ? Colors.black.withValues(alpha: 0.38)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.black.withValues(alpha: 0.06)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          CupertinoIcons.ellipsis,
                          size: 15,
                          color: hasCover
                              ? Colors.white
                              : AppColors.textSecondary(isDark),
                        ),
                      ),
                    ),
                  ),
                  // Subtle Apple-style count pill (bottom-left)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: hasCover
                            ? Colors.black.withValues(alpha: 0.45)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.white.withValues(alpha: 0.85)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$totalItems',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: hasCover
                              ? Colors.white
                              : AppColors.textPrimary(isDark),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              album['title'],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: AppColors.textPrimary(isDark),
              ),
            ),
          ),
          const SizedBox(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              hasDesc ? desc.trim() : _albumCountLabel(subCount, count),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                letterSpacing: -0.1,
                color: AppColors.textSecondary(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderPlaceholder(Color color, bool isDark) {
    return Container(
      color: isDark
          ? AppColors.darkCard
          : color.withValues(alpha: 0.10),
      child: Center(
        child: Icon(
          CupertinoIcons.folder_fill,
          size: 54,
          color: color.withValues(alpha: isDark ? 0.9 : 0.82),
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
              title: AppStrings.t('records'),
              kicker: dateKicker,
              actions: [
                IosNavIconButton(
                  icon: CupertinoIcons.add,
                  color: AppColors.teal,
                  tooltip: AppStrings.t('new_record_album'),
                  onPressed: _createAlbum,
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
                  if (_albums.isEmpty)
                    AppCard(
                      child: EmptyStateView(
                        icon: CupertinoIcons.photo_on_rectangle,
                        accentColor: AppColors.teal,
                        title: AppStrings.t('no_albums_yet'),
                        description: AppStrings.t('no_albums_desc'),
                        actionLabel: AppStrings.t('create_new_album'),
                        onAction: _createAlbum,
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 18,
                        childAspectRatio: 0.77,
                      ),
                      itemCount: _albums.length,
                      itemBuilder: (context, i) =>
                          _buildAlbumCard(_albums[i], isDark),
                    ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
