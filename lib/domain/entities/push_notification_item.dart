class PushNotificationItem {
  const PushNotificationItem({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.orderId,
    required this.orderStatus,
    required this.source,
    required this.isRead,
    required this.receivedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final String orderId;
  final String orderStatus;
  final String source;
  final bool isRead;
  final DateTime receivedAt;

  PushNotificationItem copyWith({bool? isRead}) {
    return PushNotificationItem(
      id: id,
      userId: userId,
      title: title,
      body: body,
      orderId: orderId,
      orderStatus: orderStatus,
      source: source,
      isRead: isRead ?? this.isRead,
      receivedAt: receivedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'userId': userId,
        'title': title,
        'body': body,
        'orderId': orderId,
        'orderStatus': orderStatus,
        'source': source,
        'isRead': isRead,
        'receivedAt': receivedAt.toIso8601String(),
      };

  factory PushNotificationItem.fromMap(Map<String, dynamic> map) {
    return PushNotificationItem(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? 'all',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      orderId: map['orderId'] as String? ?? '',
      orderStatus: map['orderStatus'] as String? ?? '',
      source: map['source'] as String? ?? 'REST API Push',
      isRead: map['isRead'] == true,
      receivedAt: DateTime.tryParse(map['receivedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
