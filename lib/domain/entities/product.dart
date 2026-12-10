import 'dart:convert';

import 'product_gallery_image.dart';

class Product {
  const Product({
    required this.id,
    required this.sku,
    required this.name,
    required this.price,
    required this.category,
    required this.stock,
    required this.description,
    required this.galleryPaths,
    this.featured = false,
  });

  final int id;
  final String sku;
  final String name;
  final double price;
  final String category;
  final int stock;
  final String description;
  final List<String> galleryPaths;
  final bool featured;

  List<ProductGalleryImage> get galleryImages {
    if (galleryPaths.isEmpty) {
      return const [ProductGalleryImage.asset('lib/assets/img/logo.png')];
    }
    return galleryPaths.map((p) {
      if (p.startsWith('http://') || p.startsWith('https://')) {
        return ProductGalleryImage.network(p, fallbackAsset: 'lib/assets/img/logo.png');
      }
      if (p.startsWith('lib/assets/')) {
        return ProductGalleryImage.asset(p);
      }
      return ProductGalleryImage.file(p);
    }).toList(growable: false);
  }

  Product copyWith({
    String? sku,
    String? name,
    double? price,
    String? category,
    int? stock,
    String? description,
    List<String>? galleryPaths,
    bool? featured,
  }) {
    return Product(
      id: id,
      sku: sku ?? this.sku,
      name: name ?? this.name,
      price: price ?? this.price,
      category: category ?? this.category,
      stock: stock ?? this.stock,
      description: description ?? this.description,
      galleryPaths: galleryPaths ?? this.galleryPaths,
      featured: featured ?? this.featured,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'sku': sku,
        'name': name,
        'price': price,
        'category': category,
        'stock': stock,
        'description': description,
        'galleryJson': jsonEncode(galleryPaths),
        'featured': featured,
      };

  factory Product.fromDbMap(Map<String, dynamic> map) {
    final rawGallery = map['galleryJson'] as String? ?? '[]';
    final decoded = (jsonDecode(rawGallery) as List<dynamic>).cast<String>();
    return Product(
      id: (map['id'] as num).toInt(),
      sku: map['sku'] as String? ?? 'SKU-0',
      name: map['name'] as String? ?? '',
      price: (map['price'] as num).toDouble(),
      category: map['category'] as String? ?? 'Consola',
      stock: (map['stock'] as num).toInt(),
      description: map['description'] as String? ?? '',
      galleryPaths: decoded,
      featured: map['featured'] == true,
    );
  }

  static const List<Product> initialCatalog = [
    Product(
      id: 1,
      sku: 'HS-NSW-ZELDA',
      name: 'Nintendo Switch Zelda Edition',
      price: 475.0,
      category: 'Consola',
      stock: 10,
      featured: true,
      description:
          'Consola Nintendo Switch OLED edición especial inspirada en The Legend of Zelda: Tears of the Kingdom.',
      galleryPaths: [
        'lib/assets/img/products/zelda_1.png',
        'lib/assets/img/products/zelda_2.png',
        'lib/assets/img/products/zelda_3.png',
      ],
    ),
    Product(
      id: 2,
      sku: 'HS-NSW-MARIO',
      name: 'Nintendo Switch Mario Edition',
      price: 379.0,
      category: 'Consola',
      stock: 5,
      featured: true,
      description:
          'Consola Nintendo Switch OLED edición Mario con acabado rojo vibrante y dock temático.',
      galleryPaths: [
        'lib/assets/img/products/prod_2_mario.png',
        'lib/assets/img/products/switch_oled.png',
        'lib/assets/img/products/switch_standing.png',
      ],
    ),
    Product(
      id: 3,
      sku: 'HS-NSW-NEON',
      name: 'Nintendo Switch Oled Neon',
      price: 379.0,
      category: 'Consola',
      stock: 7,
      description:
          'Nintendo Switch OLED con controles Joy-Con Neon, pantalla de 7 pulgadas y kit inicial.',
      galleryPaths: [
        'lib/assets/img/products/prod_3_neon.png',
        'lib/assets/img/products/switch_oled.png',
        'lib/assets/img/products/switch_handheld.png',
      ],
    ),
    Product(
      id: 4,
      sku: 'HS-NSW-SPLAT',
      name: 'Nintendo Switch Splatoon Edition',
      price: 425.0,
      category: 'Consola',
      stock: 6,
      description:
          'Consola Nintendo Switch OLED edición especial con degradados y arte exclusivo de Splatoon 3.',
      galleryPaths: [
        'lib/assets/img/products/prod_4_splatoon.png',
        'lib/assets/img/products/switch_oled.png',
        'lib/assets/img/products/switch_standing.png',
      ],
    ),
    Product(
      id: 5,
      sku: 'HS-ASUS-ALLY',
      name: 'Asus Rog Ally Extreme Z1',
      price: 749.0,
      category: 'Consola',
      stock: 4,
      featured: true,
      description:
          'Consola portátil ASUS ROG Ally con procesador AMD Ryzen Z1 Extreme, 16GB RAM y 512GB NVMe.',
      galleryPaths: [
        'lib/assets/img/products/prod_5_rog_ally.png',
        'lib/assets/img/products/rog_ally.png',
        'lib/assets/img/products/rog_ally_19.png',
      ],
    ),
    Product(
      id: 6,
      sku: 'HS-VALVE-DECK',
      name: 'Valve Steam Deck OLED',
      price: 790.0,
      category: 'Consola',
      stock: 2,
      description:
          'Consola portátil Valve Steam Deck OLED de 512GB con pantalla HDR de 90Hz para toda tu biblioteca Steam.',
      galleryPaths: [
        'lib/assets/img/products/prod_6_steam_deck.png',
        'lib/assets/img/products/steam_oled.png',
        'lib/assets/img/products/steam_compare.png',
      ],
    ),
    Product(
      id: 7,
      sku: 'HS-PS5-RED',
      name: 'Palanca PS5 Cosmic Red',
      price: 95.9,
      category: 'Accesorio',
      stock: 5,
      description:
          'Control inalámbrico DualSense para PlayStation 5 en edición Cosmic Red con gatillos adaptativos.',
      galleryPaths: [
        'lib/assets/img/products/prod_7_ps5_red.png',
        'lib/assets/img/products/dualsense.png',
        'lib/assets/img/products/dualsense_photo.png',
      ],
    ),
    Product(
      id: 8,
      sku: 'HS-PS5-ASTRO',
      name: 'Palanca PS5 Astro Bot',
      price: 125.9,
      category: 'Accesorio',
      stock: 9,
      featured: true,
      description:
          'Control inalámbrico DualSense edición limitada Astro Bot con detalles táctiles exclusivos.',
      galleryPaths: [
        'lib/assets/img/products/prod_8_ps5_astro.png',
        'lib/assets/img/products/dualsense_chroma.png',
        'lib/assets/img/products/dualsense.png',
      ],
    ),
    Product(
      id: 9,
      sku: 'HS-PS5-SPIDEY',
      name: 'Palanca PS5 Spider-Man',
      price: 89.9,
      category: 'Accesorio',
      stock: 10,
      description:
          'Control inalámbrico DualSense con diseño inspirado en Marvel Spider-Man 2.',
      galleryPaths: [
        'lib/assets/img/products/prod_9_ps5_spidey.png',
        'lib/assets/img/products/dualsense_photo.png',
        'lib/assets/img/products/dualsense.png',
      ],
    ),
    Product(
      id: 10,
      sku: 'HS-XBOX-MC',
      name: 'Palanca XBOX Minecraft',
      price: 65.1,
      category: 'Accesorio',
      stock: 3,
      description:
          'Control inalámbrico Xbox edición especial Creeper / Minecraft con agarre texturizado.',
      galleryPaths: [
        'lib/assets/img/products/prod_10_xbox_mc.png',
        'lib/assets/img/products/xbox_green.png',
        'lib/assets/img/products/xbox_white.png',
      ],
    ),
    Product(
      id: 11,
      sku: 'HS-XBOX-TF',
      name: 'Palanca XBOX TitanFall',
      price: 162.4,
      category: 'Accesorio',
      stock: 7,
      description:
          'Control coleccionable Xbox edición limitada Titanfall con acabado industrial.',
      galleryPaths: [
        'lib/assets/img/products/prod_11_xbox_tf.png',
        'lib/assets/img/products/xbox_white.png',
        'lib/assets/img/products/xbox_wired.png',
      ],
    ),
    Product(
      id: 12,
      sku: 'HS-XBOX-COD',
      name: 'Palanca XBOX Call Of Duty',
      price: 162.4,
      category: 'Accesorio',
      stock: 13,
      description:
          'Control coleccionable Xbox edición Call of Duty con triggers de alta respuesta.',
      galleryPaths: [
        'lib/assets/img/products/prod_12_xbox_cod.png',
        'lib/assets/img/products/xbox_green.png',
        'lib/assets/img/products/xbox_wired.png',
      ],
    ),
    Product(
      id: 13,
      sku: 'HS-PKM-ETB',
      name: 'Pokémon TCG Elite Trainer Box',
      price: 59.9,
      category: 'Pokémon',
      stock: 8,
      featured: true,
      description:
          'Caja Elite Trainer Box oficial Pokémon TCG con 9 sobres, fundas protectoras y dados metálicos.',
      galleryPaths: [
        'lib/assets/img/categories/cat_pokemon.png',
        'lib/assets/img/logo.png',
      ],
    ),
    Product(
      id: 14,
      sku: 'HS-CEL-ROG',
      name: 'ASUS ROG Phone Gaming Edition',
      price: 899.0,
      category: 'Celular',
      stock: 4,
      description:
          'Smartphone gamer AMOLED 165Hz con gatillos ultrasónicos AirTrigger y refrigeración avanzada.',
      galleryPaths: [
        'lib/assets/img/categories/cat_celulares.png',
        'lib/assets/img/products/rog_ally_20.png',
      ],
    ),
  ];
}
