import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../db/database_helper.dart';
import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../utils/album_colors.dart';
import '../utils/med_icons.dart';
import '../widgets/app_card.dart';
import '../widgets/custom_bottom_sheet.dart';
import '../widgets/ios_components.dart';
import '../widgets/empty_state.dart';

class AlbumDetailScreen extends StatefulWidget {
  final Map<String, dynamic> album;
  const AlbumDetailScreen({super.key, required this.album});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  List<Map<String, dynamic>> _subAlbums = [];
  Map<int, Map<String, dynamic>> _summaries = {};
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};

  int get _albumId => widget.album['id'] as int;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final results = await Future.wait([
      db.getAlbums(parentId: _albumId),
      db.getAlbumSummaries(),
      db.getAlbumItems(_albumId),
    ]);
    if (!mounted) return;
    setState(() {
      _subAlbums = results[0] as List<Map<String, dynamic>>;
      _summaries = results[1] as Map<int, Map<String, dynamic>>;
      _items = results[2] as List<Map<String, dynamic>>;
      _loading = false;
      final validIds = _items.map((e) => e['id'] as int).toSet();
      _selectedIds.removeWhere((id) => !validIds.contains(id));
      if (_items.isEmpty) {
        _selectionMode = false;
        _selectedIds.clear();
      }
    });
  }

  void _enterSelectionMode([int? initialId]) {
    setState(() {
      _selectionMode = true;
      _selectedIds.clear();
      if (initialId != null) _selectedIds.add(initialId);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedIds.length == _items.length) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(_items.map((e) => e['id'] as int));
      }
    });
  }

  List<({Map<String, dynamic> album, int depth, String path})>
      _buildDestinationList(List<Map<String, dynamic>> allAlbums) {
    final byParent = <int?, List<Map<String, dynamic>>>{};
    for (final a in allAlbums) {
      final pid = a['parent_id'] as int?;
      byParent.putIfAbsent(pid, () => []).add(a);
    }

    final ordered = <({Map<String, dynamic> album, int depth, String path})>[];
    void visit(int? parentId, int depth, String prefix) {
      final children = byParent[parentId] ?? const [];
      for (final child in children) {
        final title = child['title'] as String;
        final fullPath = prefix.isEmpty ? title : '$prefix / $title';
        if (child['id'] as int != _albumId) {
          ordered.add((album: child, depth: depth, path: fullPath));
        }
        visit(child['id'] as int, depth + 1, fullPath);
      }
    }

    visit(null, 0, '');
    return ordered;
  }

  Future<void> _moveSelectedPhotos() async {
    if (_selectedIds.isEmpty) return;
    final allAlbums = await DatabaseHelper.instance.getAllAlbums();
    final destinations = _buildDestinationList(allAlbums);
    if (!mounted) return;

    final count = _selectedIds.length;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return CustomBottomSheet(
          title: 'Move $count ${count == 1 ? 'Photo' : 'Photos'}',
          subtitle: 'Choose a destination album',
          child: destinations.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      Icon(
                        CupertinoIcons.folder,
                        size: 40,
                        color: AppColors.textTertiary(isDark),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No other albums yet.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create another album or sub-album first to move photos there.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(sheetCtx).size.height * 0.5,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: destinations.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 52,
                      color: AppColors.separator(isDark),
                    ),
                    itemBuilder: (_, i) {
                      final entry = destinations[i];
                      final album = entry.album;
                      final color = colorFromHex(album['color'] ?? '30B0C7');
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          onTap: () async {
                            final idsToMove = _selectedIds.toList();
                            await DatabaseHelper.instance.moveAlbumItems(
                              idsToMove,
                              album['id'] as int,
                            );
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            _exitSelectionMode();
                            await _load();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Moved ${idsToMove.length} ${idsToMove.length == 1 ? 'photo' : 'photos'} to "${album['title']}".',
                                ),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              4.0 + (entry.depth.clamp(0, 3) * 16.0),
                              12,
                              8,
                              12,
                            ),
                            child: Row(
                              children: [
                                IosIconBadge(
                                  icon: CupertinoIcons.folder_fill,
                                  color: color,
                                  size: 34,
                                  iconSize: 17,
                                  filled: false,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        album['title'] as String,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary(isDark),
                                        ),
                                      ),
                                      if (entry.depth > 0)
                                        Text(
                                          entry.path,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color:
                                                AppColors.textSecondary(isDark),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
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
                    },
                  ),
                ),
        );
      },
    );
  }

  Future<void> _deleteSelectedPhotos() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final confirm = await showIosConfirmDialog(
      context: context,
      title: 'Delete $count ${count == 1 ? 'Photo' : 'Photos'}?',
      message:
          'Are you sure you want to permanently delete the selected ${count == 1 ? 'photo' : 'photos'}?',
      confirmLabel: 'Delete',
    );
    if (!confirm) return;

    await DatabaseHelper.instance.deleteAlbumItems(_selectedIds.toList());
    _exitSelectionMode();
    _load();
  }

  Widget _colorPicker(
    String selected,
    void Function(String) onPick,
    StateSetter setSheetState,
    bool isDark,
  ) {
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
                ? const Icon(
                    CupertinoIcons.checkmark_alt,
                    color: Colors.white,
                    size: 18,
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _createSubAlbum() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedColor =
        (widget.album['color'] as String?) ?? albumColorHex[0];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (modalContext, setSheetState) {
          final isDark = Theme.of(modalContext).brightness == Brightness.dark;
          return CustomBottomSheet(
            title: AppStrings.t('new_sub_album'),
            subtitle: 'Inside "${widget.album['title']}"',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    labelText: 'Album Title *',
                    hintText: 'e.g. January Labs, ECG Results',
                    prefixIcon: Icon(CupertinoIcons.folder, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'e.g. Follow-up checkup photos',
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
                _colorPicker(
                  selectedColor,
                  (hex) => selectedColor = hex,
                  setSheetState,
                  isDark,
                ),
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
                      parentId: _albumId,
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

  Future<void> _editSubAlbum(Map<String, dynamic> album) async {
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
            title: 'Edit Album',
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
                _colorPicker(
                  selectedColor,
                  (hex) => selectedColor = hex,
                  setSheetState,
                  isDark,
                ),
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
                  child: const Text(
                    'Save Changes',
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
                  child: const Text(
                    'Delete Album',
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

  Future<void> _addPhoto() async {
    final source = await showCupertinoModalPopup<ImageSource>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Add Record Photos'),
        message: const Text(
          'Take a photo or select one or multiple photos from your library',
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, ImageSource.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
            child: const Text('Choose from Library (Single or Multiple)'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppStrings.t('cancel')),
        ),
      ),
    );
    if (source == null) return;

    final List<XFile> pickedFiles;
    if (source == ImageSource.camera) {
      final single = await ImagePicker()
          .pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 1600);
      if (single == null) return;
      pickedFiles = [single];
    } else {
      pickedFiles = await ImagePicker()
          .pickMultiImage(imageQuality: 85, maxWidth: 1600);
      if (pickedFiles.isEmpty) return;
    }

    final dir = await getApplicationDocumentsDirectory();
    final baseTs = DateTime.now().millisecondsSinceEpoch;
    final savedPaths = <String>[];
    for (int i = 0; i < pickedFiles.length; i++) {
      final fileName = 'rx_${baseTs}_$i.jpg';
      final saved = await File(pickedFiles[i].path).copy('${dir.path}/$fileName');
      savedPaths.add(saved.path);
    }

    if (!mounted) return;
    final label = await _promptPhotoLabel(
      imagePath: savedPaths.first,
      photoCount: savedPaths.length,
    );
    if (!mounted) return;

    final db = DatabaseHelper.instance;
    final today = db.formatDate(DateTime.now());
    for (final path in savedPaths) {
      await db.insertAlbumItem(
        _albumId,
        path,
        today,
        label: label,
      );
    }
    _load();

    if (savedPaths.length > 1 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added ${savedPaths.length} photos to album.'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<String?> _promptPhotoLabel({
    required String imagePath,
    String? initialLabel,
    int photoCount = 1,
  }) async {
    final ctrl = TextEditingController(text: initialLabel ?? '');
    final isBulk = photoCount > 1;
    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return CustomBottomSheet(
          title: initialLabel != null
              ? 'Edit Label'
              : (isBulk
                  ? 'Label $photoCount Photos (Optional)'
                  : 'Label Photo (Optional)'),
          subtitle: isBulk
              ? 'Apply one label to all $photoCount photos, or leave blank to label individually later'
              : 'Add a medicine name or note to easily find this photo',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 120,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        File(imagePath),
                        fit: BoxFit.cover,
                        cacheWidth: 400,
                      ),
                      if (isBulk)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              '+${photoCount - 1} more',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: !isBulk,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 16),
                decoration: const InputDecoration(
                  labelText: 'Label / Description',
                  hintText: 'e.g. Amlodipine 5mg, Lab Result',
                  prefixIcon: Icon(CupertinoIcons.tag, size: 19),
                ),
              ),
              const SizedBox(height: 18),
              CupertinoButton(
                color: AppColors.teal,
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 15),
                onPressed: () => Navigator.pop(sheetCtx, ctrl.text.trim()),
                child: Text(
                  initialLabel != null
                      ? AppStrings.t('save_label')
                      : (isBulk
                          ? 'Save $photoCount Photos'
                          : AppStrings.t('save_photo')),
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
    );
    return result;
  }

  void _viewFull(int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PhotoGalleryViewer(
          items: List<Map<String, dynamic>>.from(_items),
          initialIndex: initialIndex,
          onChanged: () {
            if (mounted) _load();
          },
        ),
      ),
    );
  }

  String _headerSubtitle() {
    final parts = <String>[];
    if (_subAlbums.isNotEmpty) {
      parts.add(
          '${_subAlbums.length} ${_subAlbums.length == 1 ? 'album' : 'albums'}');
    }
    if (_items.isNotEmpty || parts.isEmpty) {
      parts.add('${_items.length} ${_items.length == 1 ? 'photo' : 'photos'}');
    }
    return parts.join(' · ');
  }

  String _albumCountLabel(int subCount, int photoCount) {
    final parts = <String>[];
    if (subCount > 0) {
      parts.add('$subCount album${subCount == 1 ? '' : 's'}');
    }
    if (photoCount > 0) {
      parts.add('$photoCount photo${photoCount == 1 ? '' : 's'}');
    }
    return parts.isEmpty ? 'Empty' : parts.join(' · ');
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

  Widget _buildSubAlbumCard(Map<String, dynamic> album, bool isDark) {
    final color = colorFromHex(album['color'] ?? '30B0C7');
    final summary = _summaries[album['id'] as int];
    final photoCount = (summary?['count'] as int?) ?? 0;
    final subCount = (summary?['subCount'] as int?) ?? 0;
    final totalItems = photoCount + subCount;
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
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () => _editSubAlbum(album),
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
              hasDesc ? desc.trim() : _albumCountLabel(subCount, photoCount),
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

  Widget _buildPhotoTile(Map<String, dynamic> item, int index, bool isDark) {
    final itemId = item['id'] as int;
    final isSelected = _selectedIds.contains(itemId);
    final label = (item['label'] as String?)?.trim();
    final hasLabel = label != null && label.isNotEmpty;

    return GestureDetector(
      onTap: () {
        if (_selectionMode) {
          _toggleSelection(itemId);
        } else {
          _viewFull(index);
        }
      },
      onLongPress: () {
        if (!_selectionMode) {
          _enterSelectionMode(itemId);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: _selectionMode && isSelected
              ? Border.all(color: AppColors.teal, width: 3)
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_selectionMode && isSelected ? 11 : 14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.file(
                File(item['image_path']),
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, _, _) => Container(
                  color: AppColors.card(isDark),
                  child: const Center(
                    child: Icon(
                      CupertinoIcons.photo,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
              if (_selectionMode && isSelected)
                Container(
                  color: AppColors.teal.withValues(alpha: 0.18),
                ),
              if (_selectionMode)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.teal
                          : Colors.black.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.8),
                    ),
                    child: isSelected
                        ? const Icon(
                            CupertinoIcons.checkmark_alt,
                            color: Colors.white,
                            size: 15,
                          )
                        : null,
                  ),
                ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 7),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: hasLabel ? 0.78 : 0.65),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasLabel) ...[
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        formatDateReadable(item['date_added']),
                        style: TextStyle(
                          fontSize: hasLabel ? 10.5 : 11,
                          color: hasLabel
                              ? Colors.white.withValues(alpha: 0.82)
                              : Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    bool isDark, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                color: AppColors.textSecondary(isDark),
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.teal,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEmpty = _subAlbums.isEmpty && _items.isEmpty;

    return Scaffold(
      appBar: AppBar(
        centerTitle: _selectionMode,
        titleSpacing: _selectionMode ? null : 0,
        leading: _selectionMode
            ? CupertinoButton(
                padding: const EdgeInsets.only(left: 12),
                onPressed: _exitSelectionMode,
                child: Text(
                  AppStrings.t('cancel'),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.teal,
                  ),
                ),
              )
            : null,
        leadingWidth: _selectionMode ? 90 : null,
        title: _selectionMode
            ? Text(
                _selectedIds.isEmpty
                    ? AppStrings.t('select_photos')
                    : '${_selectedIds.length} ${AppStrings.t('selected_count')}',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.album['title'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _headerSubtitle(),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
        actions: _selectionMode
            ? [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onPressed: _toggleSelectAll,
                  child: Text(
                    _selectedIds.length == _items.length
                        ? AppStrings.t('deselect_all')
                        : AppStrings.t('select_all'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.teal,
                    ),
                  ),
                ),
              ]
            : [
                if (_items.isNotEmpty)
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    onPressed: () => _enterSelectionMode(),
                    child: Text(
                      AppStrings.t('select'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal,
                      ),
                    ),
                  ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  onPressed: _createSubAlbum,
                  child: const Icon(
                    CupertinoIcons.folder_badge_plus,
                    color: AppColors.teal,
                    size: 22,
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.only(left: 2, right: 12),
                  onPressed: _addPhoto,
                  child: const Icon(
                    CupertinoIcons.add,
                    color: AppColors.teal,
                    size: 24,
                  ),
                ),
              ],
      ),
      bottomNavigationBar: _selectionMode
          ? Container(
              decoration: BoxDecoration(
                color: AppColors.card(isDark),
                border: Border(
                  top: BorderSide(color: AppColors.separator(isDark)),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoButton(
                          color: _selectedIds.isEmpty
                              ? AppColors.teal.withValues(alpha: 0.35)
                              : AppColors.teal,
                          borderRadius: BorderRadius.circular(12),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          onPressed: _selectedIds.isEmpty
                              ? null
                              : _moveSelectedPhotos,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.folder,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                AppStrings.t('move_to_album'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      CupertinoButton(
                        color: _selectedIds.isEmpty
                            ? AppColors.danger.withValues(alpha: 0.25)
                            : AppColors.danger.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : _deleteSelectedPhotos,
                        child: Icon(
                          CupertinoIcons.trash,
                          size: 20,
                          color: _selectedIds.isEmpty
                              ? AppColors.danger.withValues(alpha: 0.45)
                              : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      AppCard(
                        child: Column(
                          children: [
                            EmptyStateView(
                              icon: CupertinoIcons.camera_fill,
                              accentColor: AppColors.teal,
                              title: AppStrings.t('album_empty_title'),
                              description: AppStrings.t('album_empty_desc'),
                              actionLabel: AppStrings.t('add_first_photo'),
                              onAction: _addPhoto,
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.only(bottom: 8),
                              onPressed: _createSubAlbum,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    CupertinoIcons.folder_badge_plus,
                                    size: 18,
                                    color: AppColors.teal,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppStrings.t('create_sub_album'),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.teal,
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
                )
              : CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    CupertinoSliverRefreshControl(onRefresh: _load),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          if (_subAlbums.isNotEmpty) ...[
                            _buildSectionHeader(
                              AppStrings.t('albums_section'),
                              isDark,
                              actionLabel: '+ ${AppStrings.t('new_record_album')}',
                              onAction: _createSubAlbum,
                            ),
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
                              itemCount: _subAlbums.length,
                              itemBuilder: (context, i) =>
                                  _buildSubAlbumCard(_subAlbums[i], isDark),
                            ),
                            if (_items.isNotEmpty) const SizedBox(height: 22),
                          ],
                          if (_items.isNotEmpty) ...[
                            if (_subAlbums.isNotEmpty)
                              _buildSectionHeader(
                                AppStrings.t('photos_section'),
                                isDark,
                                actionLabel: '+ ${AppStrings.t('add')}',
                                onAction: _addPhoto,
                              ),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 0.85,
                              ),
                              itemCount: _items.length,
                              itemBuilder: (context, i) =>
                                  _buildPhotoTile(_items[i], i, isDark),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _PhotoGalleryViewer extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final int initialIndex;
  final VoidCallback onChanged;

  const _PhotoGalleryViewer({
    required this.items,
    required this.initialIndex,
    required this.onChanged,
  });

  @override
  State<_PhotoGalleryViewer> createState() => _PhotoGalleryViewerState();
}

class _PhotoGalleryViewerState extends State<_PhotoGalleryViewer> {
  late final PageController _pageController;
  late List<Map<String, dynamic>> _items;
  late int _currentIndex;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _items = widget.items.map((e) => Map<String, dynamic>.from(e)).toList();
    _currentIndex = widget.initialIndex.clamp(0, _items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _editCurrentLabel() async {
    if (_items.isEmpty) return;
    final current = _items[_currentIndex];
    final ctrl = TextEditingController(
      text: (current['label'] as String?) ?? '',
    );

    final updated = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => CustomBottomSheet(
        title: AppStrings.t('photo_label'),
        subtitle: 'Add or edit the description for this photo',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Label / Description',
                hintText: 'e.g. Amlodipine 5mg, Lab Result',
                prefixIcon: Icon(CupertinoIcons.tag, size: 19),
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton(
              color: AppColors.teal,
              borderRadius: BorderRadius.circular(14),
              padding: const EdgeInsets.symmetric(vertical: 15),
              onPressed: () => Navigator.pop(sheetCtx, ctrl.text.trim()),
              child: Text(
                AppStrings.t('save_label'),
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

    if (updated == null) return;
    final normalized = updated.isEmpty ? null : updated;
    await DatabaseHelper.instance.updateAlbumItemLabel(
      current['id'] as int,
      normalized,
    );
    widget.onChanged();
    if (!mounted) return;
    setState(() {
      _items[_currentIndex]['label'] = normalized;
    });
  }

  Future<void> _deleteCurrent() async {
    if (_items.isEmpty) return;
    final current = _items[_currentIndex];
    final confirm = await showIosConfirmDialog(
      context: context,
      title: 'Delete Photo?',
      message: 'Are you sure you want to delete this photo from the album?',
      confirmLabel: 'Delete',
    );
    if (!confirm) return;

    await DatabaseHelper.instance.deleteAlbumItem(current['id'] as int);
    widget.onChanged();

    if (!mounted) return;
    if (_items.length <= 1) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _items.removeAt(_currentIndex);
      if (_currentIndex >= _items.length) {
        _currentIndex = _items.length - 1;
      }
      _isZoomed = false;
    });
    _pageController.jumpToPage(_currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final current = _items[_currentIndex];
    final currentLabel = (current['label'] as String?)?.trim();
    final hasLabel = currentLabel != null && currentLabel.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Icon(CupertinoIcons.xmark, color: Colors.white),
        ),
        title: Column(
          children: [
            Text(
              formatDateReadable(current['date_added']),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (_items.length > 1)
              Text(
                '${_currentIndex + 1} of ${_items.length}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            onPressed: _editCurrentLabel,
            child: const Icon(
              CupertinoIcons.tag_fill,
              color: Colors.white,
              size: 20,
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.only(left: 4, right: 14),
            onPressed: _deleteCurrent,
            child: const Icon(
              CupertinoIcons.trash,
              color: AppColors.danger,
              size: 21,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            physics: _isZoomed
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            itemCount: _items.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
                _isZoomed = false;
              });
            },
            itemBuilder: (context, index) {
              final item = _items[index];
              return _ZoomablePhotoPage(
                key: ValueKey(item['id']),
                imagePath: item['image_path'] as String,
                onZoomChanged: (zoomed) {
                  if (_isZoomed != zoomed) {
                    setState(() => _isZoomed = zoomed);
                  }
                },
              );
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: GestureDetector(
                onTap: _editCurrentLabel,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.tag,
                        size: 16,
                        color: hasLabel
                            ? AppColors.teal
                            : Colors.white.withValues(alpha: 0.55),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          hasLabel ? currentLabel : AppStrings.t('tap_add_label'),
                          style: TextStyle(
                            color: hasLabel
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.55),
                            fontSize: 14.5,
                            fontWeight:
                                hasLabel ? FontWeight.w500 : FontWeight.w400,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        CupertinoIcons.pencil,
                        size: 15,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomablePhotoPage extends StatefulWidget {
  final String imagePath;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePhotoPage({
    super.key,
    required this.imagePath,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage> {
  final _transformCtrl = TransformationController();

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _handleInteractionUpdate(ScaleUpdateDetails _) {
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    widget.onZoomChanged(scale > 1.02);
  }

  void _handleDoubleTap() {
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    if (scale > 1.02) {
      _transformCtrl.value = Matrix4.identity();
      widget.onZoomChanged(false);
    } else {
      _transformCtrl.value = Matrix4.diagonal3Values(2.2, 2.2, 1.0);
      widget.onZoomChanged(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: _handleDoubleTap,
      child: Center(
        child: InteractiveViewer(
          transformationController: _transformCtrl,
          minScale: 1.0,
          maxScale: 4.0,
          onInteractionUpdate: _handleInteractionUpdate,
          onInteractionEnd: (_) {
            final scale = _transformCtrl.value.getMaxScaleOnAxis();
            widget.onZoomChanged(scale > 1.02);
          },
          child: Image.file(
            File(widget.imagePath),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Center(
              child: Icon(
                CupertinoIcons.photo,
                color: Colors.white54,
                size: 48,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
