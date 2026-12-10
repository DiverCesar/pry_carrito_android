class ProductGalleryImage {
  const ProductGalleryImage.asset(this.assetPath)
      : url = null,
        filePath = null,
        fallbackAsset = null;

  const ProductGalleryImage.file(this.filePath)
      : assetPath = null,
        url = null,
        fallbackAsset = null;

  const ProductGalleryImage.network(this.url, {required this.fallbackAsset})
      : assetPath = null,
        filePath = null;

  final String? url;
  final String? assetPath;
  final String? filePath;
  final String? fallbackAsset;
}
