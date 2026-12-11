import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:happer_app/features/creator/creator_tab_key.dart';
import 'package:happer_app/features/missions/data/models/mission_model.dart';
import 'package:happer_app/features/missions/screens/select_products_screen.dart';
import 'package:happer_app/features/selfies/controllers/selfie_controller.dart';
import 'package:happer_app/features/selfies/bindings/selfie_binding.dart';
import 'package:happer_app/shared/widgets/happer_app_bar.dart';
import 'package:happer_app/l10n/app_localizations.dart';
import 'package:happer_app/core/utils/app_l10n.dart';
import 'package:happer_app/core/utils/snackbar.dart';

/// Maximum number of images a single selfie post can contain.
const int kMaxSelfieImages = 5;

class _Product {
  final String id;
  final String brandId;
  final String variantId;
  final String name;
  final String brandName;
  final String brandPicture;
  final String imageUrl;
  final String? missionId;

  _Product({
    required this.id,
    required this.brandId,
    required this.variantId,
    required this.name,
    required this.brandName,
    required this.brandPicture,
    required this.imageUrl,
    this.missionId,
  });

  /// Builds the product list for a chosen Mission — the only source of
  /// taggable products on this screen now (the old free-pick Linked
  /// Products catalog has been replaced by Mission-scoped selection).
  factory _Product.fromMission(MissionModel mission, MissionProductModel p) {
    return _Product(
      id: p.productId,
      brandId: mission.brandId,
      variantId: p.variantId,
      name: p.productName.isNotEmpty ? p.productName : appL10n.unknown,
      brandName: mission.brandName,
      brandPicture: mission.brandPicture,
      imageUrl: p.productImage,
      missionId: mission.id,
    );
  }

  Map<String, dynamic> toLinkedProduct() => {
        'product_id': id,
        'brand_id': brandId,
        'variant_id': variantId,
        if (missionId != null && missionId!.isNotEmpty)
          'mission_id': missionId,
      };
}

class ImageCropScreen extends StatefulWidget {
  final File imageFile;

  /// Extra images picked in the same batch. [imageFile] stays the cover.
  /// Trimmed away for normal users, who may only post a single image.
  final List<File> additionalImages;

  const ImageCropScreen({
    super.key,
    required this.imageFile,
    this.additionalImages = const [],
  });

  @override
  State<ImageCropScreen> createState() => _ImageCropScreenState();
}

class _ImageCropScreenState extends State<ImageCropScreen> {
  MissionModel? _selectedMission;
  int _userType = 0;
  final TextEditingController _captionController = TextEditingController();

  // Selected images (up to [kMaxSelfieImages]). The first one is the cover.
  final List<File> _images = [];
  int _previewIndex = 0;

  late final SelfieController _selfieController;

  @override
  void initState() {
    super.initState();
    _images.add(widget.imageFile);
    // Extra images from a multi-select. Capped here and trimmed again in
    // _loadUserTypeAndProducts once we know whether this is a creator.
    _images.addAll(
      widget.additionalImages.take(kMaxSelfieImages - _images.length),
    );
    if (!Get.isRegistered<SelfieController>()) {
      SelfieBinding().dependencies();
    }
    _selfieController = Get.find<SelfieController>();
    _loadUserTypeAndProducts();
  }

  // Only creators post multi-image + captioned selfies. Normal users are
  // limited to a single image with no caption.
  bool get _isCreator => _userType == 1;

  bool get _canAddMore => _isCreator && _images.length < kMaxSelfieImages;

  Future<void> _addImage() async {
    if (!_canAddMore) {
      showAppSnackBar(
        AppLocalizations.of(context).maxImagesReached(kMaxSelfieImages),
        isSuccess: false,
      );
      return;
    }
    final cropTitle = AppLocalizations.of(context).dashCropYourPhoto;
    final source = await _pickImageSource();
    if (source == null) return;

    final remaining = kMaxSelfieImages - _images.length;
    // Gallery supports picking several at once; the camera is one shot.
    final List<XFile> picked;
    if (source == ImageSource.gallery) {
      picked = await ImagePicker().pickMultiImage(limit: remaining);
    } else {
      final shot = await ImagePicker().pickImage(source: ImageSource.camera);
      picked = shot == null ? <XFile>[] : [shot];
    }
    if (picked.isEmpty) return;
    // Same safety net as the dashboard picker: never drop photos in silence.
    if (picked.length > remaining && mounted) {
      showAppSnackBar(
        AppLocalizations.of(context).maxImagesReached(kMaxSelfieImages),
        isSuccess: false,
      );
    }

    for (final file in picked.take(remaining)) {
      final cropped = await ImageCropper().cropImage(
        sourcePath: file.path,
        maxWidth: 800,
        maxHeight: 1000,
        compressQuality: 50,
        compressFormat: ImageCompressFormat.jpg,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: cropTitle,
            toolbarColor: Colors.white,
            backgroundColor: Colors.black,
            aspectRatioPresets: const [_Portrait4x5()],
            lockAspectRatio: true,
            initAspectRatio: const _Portrait4x5(),
            // Same as the dashboard cropper: no Crop / Rotate / Scale tabs.
            hideBottomControls: true,
          ),
          IOSUiSettings(
            title: cropTitle,
            aspectRatioPresets: const [_Portrait4x5()],
            aspectRatioLockEnabled: true,
            aspectRatioPickerButtonHidden: true,
            resetAspectRatioEnabled: false,
            rotateButtonsHidden: true,
          ),
        ],
      );
      // Skipping a crop drops just that image, not the rest of the batch.
      if (cropped == null) continue;
      if (!mounted) return;
      setState(() {
        _images.add(File(cropped.path));
        _previewIndex = _images.length - 1;
      });
    }
  }

  Future<ImageSource?> _pickImageSource() {
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(l10n.prendreUnePhoto),
              onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chooseFromGallery),
              onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  void _removeImage(int index) {
    if (_images.length <= 1) return; // keep at least one image
    setState(() {
      _images.removeAt(index);
      if (_previewIndex >= _images.length) {
        _previewIndex = _images.length - 1;
      }
    });
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _loadUserTypeAndProducts() async {
    // Always fetch fresh: SelfieController persists across account switches, so
    // a cached currentUser can be stale (e.g. the previous normal user). Using
    // it would wrongly hide the creator-only caption + multi-image UI when a
    // creator logs in after a normal user.
    await _selfieController.fetchCurrentUser();
    final userType = _selfieController.currentUser.value?.usersType ?? 0;
    setState(() {
      _userType = userType;
      // Normal users post a single image, so drop anything extra that came
      // from a multi-select before it can reach the upload.
      if (userType != 1 && _images.length > 1) {
        _images.removeRange(1, _images.length);
        _previewIndex = 0;
      }
    });
  }

  /// The products tagged on this look, sourced entirely from the chosen
  /// Mission — there is no free-pick catalog on this screen anymore.
  List<_Product> get _selectedProducts {
    final mission = _selectedMission;
    if (mission == null) return [];
    return mission.products
        .map((p) => _Product.fromMission(mission, p))
        .toList();
  }

  Future<void> _openMissionProducts() async {
    final result = await Navigator.of(context).push<MissionModel>(
      MaterialPageRoute(builder: (_) => const SelectProductsScreen()),
    );
    if (result != null && mounted) {
      setState(() => _selectedMission = result);
    }
  }

  void _openHapperCatalogStub() {
    showAppSnackBar(AppLocalizations.of(context).happerCatalogComingSoonMessage);
  }

  Future<void> _uploadSelfie() async {
    final l10n = AppLocalizations.of(context);
    final selected = _selectedProducts;

    if (_userType == 1 && selected.isEmpty) {
      showAppSnackBar(l10n.selectAtLeastOneProduct, isSuccess: false);
      return;
    }

    final linkedProducts = selected.map((p) => p.toLinkedProduct()).toList();

    final success = await _selfieController.uploadAndSubmitSelfieImages(
      _images.map((f) => f.path).toList(),
      linkedProducts: linkedProducts,
      caption: _isCreator ? _captionController.text : '',
    );
    if (success && mounted) {
      _selfieController.fetchMySelfies(refresh: true);
      Navigator.of(context).popUntil((route) => route.isFirst);
      creatorTabKey.currentState?.forceRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: HapperAppBar(title: l10n.sharePhotoTitle),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        height: MediaQuery.of(context).size.width,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Stack(
                          children: [
                            Image.file(
                              _images[_previewIndex],
                              key: ValueKey(_images[_previewIndex].path),
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            CustomPaint(
                              size:
                                  const Size(double.infinity, double.infinity),
                              painter: _GridPainter(),
                            ),
                          ],
                        ),
                      ),
                      // Creators can add up to 5 images; normal users keep the
                      // single cover image, so the strip is hidden for them.
                      if (_isCreator) _buildThumbnailStrip(l10n),
                      // Caption is a creator-only field.
                      if (_isCreator)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.captionLabel,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Lato',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _captionController,
                                minLines: 1,
                                maxLines: 2,
                                maxLength: 150,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: const TextStyle(fontFamily: 'Lato'),
                                decoration: InputDecoration(
                                  hintText: l10n.captionHint,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_isCreator)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.addProductsTitle,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Lato',
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildMissionProductsCard(l10n),
                              const SizedBox(height: 10),
                              _buildHapperCatalogCard(l10n),
                              if (_selectedMission != null) ...[
                                const SizedBox(height: 16),
                                _buildSelectedProductsPreview(),
                              ],
                            ],
                          ),
                        ),
                      // The Share button scrolls with the content instead of
                      // being pinned to the bottom — a fixed bar ate the space
                      // the product list needs, so the products sat off-screen.
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          8,
                          16,
                          24 + MediaQuery.of(context).padding.bottom,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: Obx(() {
                            final isUploading =
                                _selfieController.isSubmitting.value;
                            return ElevatedButton(
                              onPressed: isUploading ? null : _uploadSelfie,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.black,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                              child: Text(l10n.shareButton),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Obx(() {
            if (!_selfieController.isSubmitting.value)
              return const SizedBox.shrink();
            return Container(
              color: Colors.black.withValues(alpha: 0.55),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          color: Colors.black,
                          strokeWidth: 3,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        l10n.uploading,
                        style: const TextStyle(
                          fontFamily: 'Lato',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.pleaseWaitMoment,
                        style: TextStyle(
                          fontFamily: 'Lato',
                          fontSize: 13,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // Horizontal strip of selected images with a remove badge + an "add" tile.
  /// Reorders the picked photos. The system gallery hands them back in its own
  /// order, so this is where the user fixes it — long-press a thumbnail and
  /// drag. Post order is [_images] order, and the badge on each thumb shows it.
  void _reorderImages(int oldIndex, int newIndex) {
    // onReorderItem already accounts for the removed slot, so newIndex is used
    // as-is here (the old onReorder callback needed a -1 fixup).
    setState(() {
      // Follow the photo being previewed rather than the slot it sat in, so
      // the big preview doesn't switch to a different picture mid-drag.
      final previewed = _images[_previewIndex];
      final moved = _images.removeAt(oldIndex);
      _images.insert(newIndex, moved);
      _previewIndex = _images.indexOf(previewed);
    });
  }

  Widget _buildThumbnailStrip(AppLocalizations l10n) {
    // Bigger than the original 56x70: these are drag targets now, and a
    // thumbnail small enough to be fiddly to grab made reordering a chore.
    const double thumbW = 76;
    const double thumbH = 96;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag is invisible until you know it exists, so say so. Only worth
          // showing once there is something to reorder.
          if (_images.length > 1) ...[
            Row(
              children: [
                Icon(Icons.drag_indicator,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    l10n.dashDragToReorder,
                    style: TextStyle(
                      fontFamily: 'Lato',
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            height: thumbH + 8,
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              // Immediate drag: touch a thumb and move it straight away. The
              // delayed (long-press) listener was in the way.
              buildDefaultDragHandles: false,
              onReorderItem: _reorderImages,
              footer: _canAddMore
                  ? GestureDetector(
                      onTap: _addImage,
                      child: Container(
                        width: thumbW,
                        height: thumbH,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add, size: 24, color: Colors.black),
                            const SizedBox(height: 2),
                            Text(
                              '${_images.length}/$kMaxSelfieImages',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'Lato',
                                  color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    )
                  : null,
              itemCount: _images.length,
              itemBuilder: (context, i) {
                return ReorderableDragStartListener(
                  key: ValueKey(_images[i].path),
                  index: i,
                  child: GestureDetector(
                    onTap: () => setState(() => _previewIndex = i),
                    child: Container(
                      width: thumbW,
                      margin: const EdgeInsets.only(right: 8),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: i == _previewIndex
                                      ? Colors.black
                                      : Colors.grey.shade300,
                                  width: i == _previewIndex ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: Image.file(
                                  _images[i],
                                  width: thumbW,
                                  height: thumbH,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          // Position badge — the order the look is published in.
                          if (_images.length > 1)
                            Positioned(
                              bottom: 5,
                              left: 5,
                              child: Container(
                                width: 21,
                                height: 21,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 1.2),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontFamily: 'Lato',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          if (_images.length > 1)
                            Positioned(
                              top: -6,
                              right: -6,
                              child: GestureDetector(
                                onTap: () => _removeImage(i),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.black,
                                    shape: BoxShape.circle,
                                  ),
                                  padding: const EdgeInsets.all(3),
                                  child: const Icon(Icons.close,
                                      size: 15, color: Colors.white),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissionProductsCard(AppLocalizations l10n) {
    final mission = _selectedMission;
    return GestureDetector(
      onTap: _openMissionProducts,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: mission != null ? const Color(0xFFF3F1FB) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                mission != null ? const Color(0xFF6C4FD1) : Colors.grey.shade300,
            width: mission != null ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F1FB),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.track_changes_outlined,
                  color: Color(0xFF6C4FD1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.missionProductsTitle,
                    style: const TextStyle(
                      fontFamily: 'Lato',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mission != null
                        ? l10n.missionProductsSelectedSubtitle(
                            mission.brandName.isNotEmpty
                                ? mission.brandName
                                : mission.name,
                            mission.products.length,
                          )
                        : l10n.missionProductsSubtitle,
                    style: TextStyle(
                      fontFamily: 'Lato',
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildHapperCatalogCard(AppLocalizations l10n) {
    return GestureDetector(
      onTap: _openHapperCatalogStub,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child:
                  Icon(Icons.storefront_outlined, color: Colors.grey.shade700),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.happerCatalogTitle,
                    style: const TextStyle(
                      fontFamily: 'Lato',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.happerCatalogSubtitle,
                    style: TextStyle(
                      fontFamily: 'Lato',
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedProductsPreview() {
    final products = _selectedProducts;
    if (products.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 155,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        itemBuilder: (context, index) {
          final product = products[index];
          return Container(
            width: 110,
            margin: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: product.imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: product.imageUrl,
                          width: 110,
                          height: 110,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              _imagePlaceholder(width: 110, height: 110),
                        )
                      : _imagePlaceholder(width: 110, height: 110),
                ),
                const SizedBox(height: 4),
                Text(
                  product.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Lato',
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _imagePlaceholder({double width = 110, double height = 150}) =>
      Container(
        height: height,
        width: width,
        color: Colors.grey.shade200,
        child: const Icon(Icons.shopping_bag_outlined,
            size: 40, color: Colors.grey),
      );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 1.0;
    for (int i = 1; i < 3; i++) {
      canvas.drawLine(Offset(0, size.height * i / 3),
          Offset(size.width, size.height * i / 3), paint);
      canvas.drawLine(Offset(size.width * i / 3, 0),
          Offset(size.width * i / 3, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 4:5 portrait crop ratio used for selfie images.
class _Portrait4x5 implements CropAspectRatioPresetData {
  const _Portrait4x5();
  @override
  String get name => '4x5';
  @override
  (int, int)? get data => (4, 5);
}
