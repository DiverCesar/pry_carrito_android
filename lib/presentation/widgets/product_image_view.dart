import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/entities/product_gallery_image.dart';

class ProductImageView extends StatelessWidget {
  const ProductImageView({super.key, required this.image, required this.fit});

  final ProductGalleryImage image;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final assetPath = image.assetPath;
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        fit: fit,
        errorBuilder: (_, _, _) => const Icon(
          Icons.videogame_asset_rounded,
          size: 48,
        ),
      );
    }

    final filePath = image.filePath;
    if (filePath != null) {
      final file = File(filePath);
      if (file.existsSync()) {
        return Image.file(file, fit: fit);
      }
      return Image.asset('lib/assets/img/logo.png', fit: fit);
    }

    return Image.network(
      image.url!,
      fit: fit,
      errorBuilder: (_, _, _) => Image.asset(
        image.fallbackAsset ?? 'lib/assets/img/logo.png',
        fit: fit,
      ),
    );
  }
}
