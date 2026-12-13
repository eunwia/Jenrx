import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../db/database_helper.dart';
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
    });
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
            title: 'New Sub-Album',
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
                  child: const Text(
                    'Create Album',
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
        title: const Text('Add Record Photo'),
        message:
            const Text('Choose a source for your prescription or lab report'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, ImageSource.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
            child: const Text('Choose from Library'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker()
        .pickImage(source: source, imageQuality: 85, maxWidth: 1600);
    if (picked == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final fileName = 'rx_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final savedImage = await File(picked.path).copy('${dir.path}/$fileName');

    final db = DatabaseHelper.instance;
    await db.insertAlbumItem(
      _albumId,
      savedImage.path,
      db.formatDate(DateTime.now()),
    );
    _load();
  }

  void _viewFull(int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PhotoGalleryViewer(
          items: List<Map<String, dynamic>>.from(_items),
          initialIndex: initialIndex,
          onDeleted: () {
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
      color: color.withValues(alpha: isDark ? 0.2 : 0.11),
      child: Center(
        child: Icon(
          CupertinoIcons.folder_fill,
          size: 46,
          color: color.withValues(alpha: 0.85),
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
                    onTap: () => _editSubAlbum(album),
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
                      : _albumCountLabel(subCount, photoCount),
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

  Widget _buildPhotoTile(Map<String, dynamic> item, int index, bool isDark) {
    return GestureDetector(
      onTap: () => _viewFull(index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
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
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.65),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Text(
                  formatDateReadable(item['date_added']),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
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
        title: Column(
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
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            onPressed: _createSubAlbum,
            child: const Icon(
              CupertinoIcons.folder_badge_plus,
              color: AppColors.teal,
              size: 22,
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.only(left: 4, right: 14),
            onPressed: _addPhoto,
            child: const Icon(
              CupertinoIcons.add,
              color: AppColors.teal,
              size: 24,
            ),
          ),
        ],
      ),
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
                              title: 'This Album Is Empty',
                              description:
                                  'Add photos of prescriptions or lab reports, or create a sub-album to organize them further.',
                              actionLabel: 'Add First Photo',
                              onAction: _addPhoto,
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.only(bottom: 8),
                              onPressed: _createSubAlbum,
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.folder_badge_plus,
                                    size: 18,
                                    color: AppColors.teal,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Create Sub-Album',
                                    style: TextStyle(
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
                              'Albums',
                              isDark,
                              actionLabel: '+ New Album',
                              onAction: _createSubAlbum,
                            ),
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
                              itemCount: _subAlbums.length,
                              itemBuilder: (context, i) =>
                                  _buildSubAlbumCard(_subAlbums[i], isDark),
                            ),
                            if (_items.isNotEmpty) const SizedBox(height: 22),
                          ],
                          if (_items.isNotEmpty) ...[
                            if (_subAlbums.isNotEmpty)
                              _buildSectionHeader(
                                'Photos',
                                isDark,
                                actionLabel: '+ Add Photo',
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
  final VoidCallback onDeleted;

  const _PhotoGalleryViewer({
    required this.items,
    required this.initialIndex,
    required this.onDeleted,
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
    _items = List<Map<String, dynamic>>.from(widget.items);
    _currentIndex = widget.initialIndex.clamp(0, _items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
    widget.onDeleted();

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
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: _deleteCurrent,
            child: const Icon(
              CupertinoIcons.trash,
              color: AppColors.danger,
              size: 21,
            ),
          ),
        ],
      ),
      body: PageView.builder(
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
