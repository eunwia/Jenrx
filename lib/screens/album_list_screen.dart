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
  int _totalPhotos = 0;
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
      db.getTotalPhotoCount(),
    ]);
    if (!mounted) return;
    setState(() {
      _albums = results[0] as List<Map<String, dynamic>>;
      _summaries = results[1] as Map<int, Map<String, dynamic>>;
      _totalPhotos = results[2] as int;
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
    final desc = album['description'] as String?;

    return AppCard(
      padding: EdgeInsets.zero,
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        await pushIos(context, AlbumDetailScreen(album: album));
        _load();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cover != null && File(cover).existsSync())
                  Image.file(
                    File(cover),
                    fit: BoxFit.cover,
                    cacheWidth: 400,
                    errorBuilder: (_, _, _) =>
                        _buildFolderPlaceholder(color, isDark),
                  )
                else
                  _buildFolderPlaceholder(color, isDark),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$totalItems',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: () => _editAlbum(album),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.ellipsis,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                const SizedBox(height: 2),
                Text(
                  desc != null && desc.isNotEmpty
                      ? desc
                      : _albumCountLabel(subCount, count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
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

  Widget _buildFolderPlaceholder(Color color, bool isDark) {
    return Container(
      color: color.withValues(alpha: isDark ? 0.2 : 0.11),
      child: Center(
        child: Icon(
          CupertinoIcons.folder_fill,
          size: 48,
          color: color.withValues(alpha: 0.85),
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
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const IosIconBadge(
                          icon: CupertinoIcons.doc_on_clipboard_fill,
                          color: AppColors.teal,
                          size: 44,
                          iconSize: 22,
                          filled: false,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.t('prescriptions_labs'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_albums.length} album${_albums.length == 1 ? '' : 's'} · $_totalPhotos photo${_totalPhotos == 1 ? '' : 's'} stored offline',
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
                  ),
                  const SizedBox(height: 16),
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
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.88,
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
