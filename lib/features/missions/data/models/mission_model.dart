class MissionProductModel {
  final String productId;
  final String productName;
  final String productImage;
  final String variantId;

  MissionProductModel({
    required this.productId,
    required this.productName,
    required this.productImage,
    required this.variantId,
  });

  factory MissionProductModel.fromJson(Map<String, dynamic> json) {
    final productRaw = json['product_id'];
    final productId = productRaw is Map
        ? (productRaw['_id'] as String? ?? '')
        : (productRaw as String? ?? '');
    final productName =
        productRaw is Map ? (productRaw['name'] as String? ?? '') : '';
    final productImage = productRaw is Map
        ? (productRaw['product_image'] as String? ?? '').trim()
        : '';

    final variantRaw = json['variant_id'];
    final variantId = variantRaw is Map
        ? (variantRaw['_id'] as String? ?? '')
        : (variantRaw as String? ?? '');

    return MissionProductModel(
      productId: productId,
      productName: productName,
      productImage: productImage,
      variantId: variantId,
    );
  }
}

/// A Creator's active Mission — a brand/campaign task with specific products
/// to feature. Selected on the "Select Products" screen in place of the old
/// free-pick Linked Products catalog.
class MissionModel {
  final String id;
  final String name;
  final String brandId;
  final String brandName;
  final String brandPicture;
  final String subtitle;
  final List<MissionProductModel> products;

  MissionModel({
    required this.id,
    required this.name,
    required this.brandId,
    required this.brandName,
    required this.brandPicture,
    required this.subtitle,
    required this.products,
  });

  /// The first product's photo, falling back to the brand logo — there's no
  /// dedicated mission cover image from the API.
  String get thumbnailUrl {
    for (final p in products) {
      if (p.productImage.isNotEmpty) return p.productImage;
    }
    return brandPicture;
  }

  factory MissionModel.fromJson(Map<String, dynamic> json) {
    final brandRaw = json['brand_id'];
    final brandId = brandRaw is Map
        ? (brandRaw['_id'] as String? ?? '')
        : (brandRaw as String? ?? '');
    final brandName =
        brandRaw is Map ? (brandRaw['name'] as String? ?? '') : '';
    final brandPicture =
        brandRaw is Map ? (brandRaw['picture'] as String? ?? '').trim() : '';

    final products = (json['products'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(MissionProductModel.fromJson)
        .toList();

    return MissionModel(
      id: json['_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      brandId: brandId,
      brandName: brandName,
      brandPicture: brandPicture,
      subtitle: json['subtitle'] as String? ?? '',
      products: products,
    );
  }
}
