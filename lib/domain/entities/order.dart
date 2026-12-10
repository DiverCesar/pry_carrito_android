import 'dart:convert';

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
  });

  final int productId;
  final String productName;
  final double unitPrice;
  final int quantity;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'unitPrice': unitPrice,
        'quantity': quantity,
      };

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        productId: (json['productId'] as num).toInt(),
        productName: json['productName'] as String? ?? '',
        unitPrice: (json['unitPrice'] as num).toDouble(),
        quantity: (json['quantity'] as num).toInt(),
      );
}

class Order {
  const Order({
    required this.id,
    required this.userId,
    required this.userName,
    required this.items,
    required this.subtotal,
    required this.iva,
    required this.total,
    required this.status,
    required this.deliveryMode,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final List<OrderItem> items;
  final double subtotal;
  final double iva;
  final double total;
  final String status; // Registrado, En preparación, Listo, Entregado
  final String deliveryMode;
  final DateTime createdAt;
  final DateTime updatedAt;

  Order copyWith({
    String? status,
    DateTime? updatedAt,
  }) {
    return Order(
      id: id,
      userId: userId,
      userName: userName,
      items: items,
      subtotal: subtotal,
      iva: iva,
      total: total,
      status: status ?? this.status,
      deliveryMode: deliveryMode,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'itemsJson': jsonEncode(items.map((e) => e.toJson()).toList()),
        'subtotal': subtotal,
        'iva': iva,
        'total': total,
        'status': status,
        'deliveryMode': deliveryMode,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  Map<String, dynamic> toApiJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'items': items.map((e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'iva': iva,
        'total': total,
        'status': status,
        'deliveryMode': deliveryMode,
      };

  factory Order.fromDbMap(Map<String, dynamic> map) {
    final rawItems = map['itemsJson'] as String? ?? '[]';
    final itemsList = (jsonDecode(rawItems) as List<dynamic>)
        .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return Order(
      id: map['id'] as String,
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Cliente',
      items: itemsList,
      subtotal: (map['subtotal'] as num).toDouble(),
      iva: (map['iva'] as num).toDouble(),
      total: (map['total'] as num).toDouble(),
      status: map['status'] as String? ?? 'Registrado',
      deliveryMode: map['deliveryMode'] as String? ?? 'Retiro en tienda',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
