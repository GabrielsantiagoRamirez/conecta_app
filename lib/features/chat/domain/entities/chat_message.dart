import 'dart:convert';

class ChatReaction {
  const ChatReaction({
    required this.emoji,
    required this.count,
    this.reactedByMe = false,
  });

  final String emoji;
  final int count;
  final bool reactedByMe;

  ChatReaction copyWith({int? count, bool? reactedByMe}) => ChatReaction(
    emoji: emoji,
    count: count ?? this.count,
    reactedByMe: reactedByMe ?? this.reactedByMe,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.messageType,
    required this.isMine,
    this.senderName,
    this.sentAt,
    this.attachmentUrl,
    this.mediaUrl,
    this.thumbnailUrl,
    this.storagePath,
    this.mediaUpdatedAt,
    this.metadataJson,
    this.replyToMessageId,
    this.durationSeconds,
    this.reactions = const [],
    this.safetyWarning,
  });

  final String id;
  final String body;
  final String messageType;
  final bool isMine;
  final String? senderName;
  final DateTime? sentAt;
  final String? attachmentUrl;
  final String? mediaUrl;
  final String? thumbnailUrl;
  final String? storagePath;
  final DateTime? mediaUpdatedAt;
  final String? metadataJson;
  final String? replyToMessageId;
  final int? durationSeconds;
  final List<ChatReaction> reactions;
  final String? safetyWarning;

  ChatMessage copyWith({
    String? body,
    List<ChatReaction>? reactions,
  }) => ChatMessage(
    id: id,
    body: body ?? this.body,
    messageType: messageType,
    isMine: isMine,
    senderName: senderName,
    sentAt: sentAt,
    attachmentUrl: attachmentUrl,
    mediaUrl: mediaUrl,
    thumbnailUrl: thumbnailUrl,
    storagePath: storagePath,
    mediaUpdatedAt: mediaUpdatedAt,
    metadataJson: metadataJson,
    replyToMessageId: replyToMessageId,
    durationSeconds: durationSeconds,
    reactions: reactions ?? this.reactions,
    safetyWarning: safetyWarning,
  );

  ChatMessage withToggledReaction(String emoji) {
    final current = [...reactions];
    final mineIndex = current.indexWhere((item) => item.reactedByMe);
    if (mineIndex >= 0 && current[mineIndex].emoji == emoji) {
      final existing = current[mineIndex];
      if (existing.count <= 1) {
        current.removeAt(mineIndex);
      } else {
        current[mineIndex] = existing.copyWith(
          count: existing.count - 1,
          reactedByMe: false,
        );
      }
      return copyWith(reactions: current);
    }
    if (mineIndex >= 0) {
      final previous = current[mineIndex];
      if (previous.count <= 1) {
        current.removeAt(mineIndex);
      } else {
        current[mineIndex] = previous.copyWith(
          count: previous.count - 1,
          reactedByMe: false,
        );
      }
    }
    final same = current.indexWhere((item) => item.emoji == emoji);
    if (same >= 0) {
      current[same] = current[same].copyWith(
        count: current[same].count + 1,
        reactedByMe: true,
      );
    } else {
      current.add(ChatReaction(emoji: emoji, count: 1, reactedByMe: true));
    }
    return copyWith(reactions: current);
  }

  bool get isImageMessage {
    final type = messageType.toLowerCase();
    return type == 'image' || type == 'sticker' || isSticker;
  }

  bool get isSticker {
    final kind = '${_metadata?['kind'] ?? _metadata?['type'] ?? ''}'
        .toLowerCase();
    return kind == 'sticker' || messageType.toLowerCase() == 'sticker';
  }

  bool get isVoiceMessage {
    final type = messageType.toLowerCase();
    return type == 'voice' || type == 'audio';
  }

  bool get isFileMessage {
    final type = messageType.toLowerCase();
    return type == 'file' && !isImageMessage && !isVideoMessage && !isVoiceMessage;
  }

  bool get isVideoMessage {
    final type = messageType.toLowerCase();
    if (type == 'video') return true;
    for (final candidate in [mediaUrl, attachmentUrl, thumbnailUrl]) {
      final value = candidate?.toLowerCase() ?? '';
      if (value.endsWith('.mp4') ||
          value.endsWith('.mov') ||
          value.endsWith('.webm') ||
          value.endsWith('.m4v')) {
        return true;
      }
    }
    return false;
  }

  String? get resolvedImageUrl {
    for (final candidate in [thumbnailUrl, mediaUrl, attachmentUrl]) {
      final text = candidate?.trim();
      if (text != null && text.startsWith('http')) return text;
    }
    return mediaUrl ?? attachmentUrl;
  }

  Map<String, dynamic>? get _metadata {
    if (metadataJson == null || metadataJson!.isEmpty) return null;
    try {
      final decoded = jsonDecode(metadataJson!);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  BookingReceipt? get bookingReceipt {
    if (messageType != 'System' || _metadata == null) return null;
    if (_metadata!['type'] != 'booking_receipt') return null;
    final booking = _metadata!['booking'] ?? _metadata!['receipt'] ?? _metadata;
    if (booking is! Map) return null;
    return BookingReceipt.fromJson(Map<String, dynamic>.from(booking));
  }

  ChatLocationPayload? get locationPayload {
    final type = messageType.toLowerCase();
    if (type != 'location') return null;
    final meta = _metadata;
    if (meta == null) return null;
    return ChatLocationPayload.fromJson(meta);
  }

  ChatSharePayload? get sharePayload {
    final type = messageType.toLowerCase();
    if (type != 'share') return null;
    final meta = _metadata;
    if (meta == null) return null;
    return ChatSharePayload.fromJson(meta);
  }

  ChatPaymentPayload? get paymentPayload {
    final type = messageType.toLowerCase();
    if (type != 'payment') return null;
    final meta = _metadata;
    if (meta == null) return null;
    return ChatPaymentPayload.fromJson(meta);
  }

  ChatGiftPayload? get giftPayload {
    final type = messageType.toLowerCase();
    if (type != 'gift') return null;
    final meta = _metadata;
    if (meta == null) return null;
    return ChatGiftPayload.fromJson(meta);
  }

  ChatMoviePayload? get moviePayload {
    final type = messageType.toLowerCase();
    final meta = _metadata;
    if (meta == null) return null;
    final payloadType =
        '${meta['shareType'] ?? meta['type'] ?? meta['kind'] ?? ''}'
            .toLowerCase();
    final isMovie =
        type.contains('movie') ||
        payloadType.contains('movie') ||
        meta['movieId'] != null ||
        meta['movie'] is Map;
    if (!isMovie) return null;
    final source = meta['movie'] is Map
        ? Map<String, dynamic>.from(meta['movie'] as Map)
        : meta;
    return ChatMoviePayload.fromJson(source);
  }
}

class ChatLocationPayload {
  const ChatLocationPayload({
    required this.latitude,
    required this.longitude,
    this.label,
    this.mapsUrl,
  });

  factory ChatLocationPayload.fromJson(Map<String, dynamic> json) {
    return ChatLocationPayload(
      latitude: _double(json['latitude'] ?? json['lat']) ?? 0,
      longitude: _double(json['longitude'] ?? json['lng'] ?? json['lon']) ?? 0,
      label: json['label']?.toString() ?? json['address']?.toString(),
      mapsUrl: json['mapsUrl']?.toString() ?? json['googleMapsUrl']?.toString(),
    );
  }

  final double latitude;
  final double longitude;
  final String? label;
  final String? mapsUrl;
}

class ChatSharePayload {
  const ChatSharePayload({
    required this.shareType,
    required this.title,
    this.subtitle,
    this.referenceId,
    this.url,
  });

  factory ChatSharePayload.fromJson(Map<String, dynamic> json) {
    return ChatSharePayload(
      shareType: '${json['shareType'] ?? json['type'] ?? 'Share'}',
      title: '${json['title'] ?? json['name'] ?? 'Compartido'}',
      subtitle: json['subtitle']?.toString(),
      referenceId: json['referenceId']?.toString() ?? json['id']?.toString(),
      url: json['url']?.toString(),
    );
  }

  final String shareType;
  final String title;
  final String? subtitle;
  final String? referenceId;
  final String? url;
}

class ChatPaymentPayload {
  const ChatPaymentPayload({
    required this.amount,
    required this.currency,
    required this.status,
    this.description,
  });

  factory ChatPaymentPayload.fromJson(Map<String, dynamic> json) {
    return ChatPaymentPayload(
      amount: _num(json['amount']) ?? 0,
      currency: '${json['currency'] ?? 'COP'}',
      status: '${json['status'] ?? json['paymentStatus'] ?? ''}',
      description: json['description']?.toString(),
    );
  }

  final num amount;
  final String currency;
  final String status;
  final String? description;
}

class ChatGiftPayload {
  const ChatGiftPayload({
    required this.giftType,
    required this.amount,
    required this.currency,
    this.description,
  });

  factory ChatGiftPayload.fromJson(Map<String, dynamic> json) {
    return ChatGiftPayload(
      giftType: '${json['giftType'] ?? json['type'] ?? 'Gift'}',
      amount: _num(json['amount']) ?? 0,
      currency: '${json['currency'] ?? 'COP'}',
      description: json['description']?.toString(),
    );
  }

  final String giftType;
  final num amount;
  final String currency;
  final String? description;
}

class ChatMoviePayload {
  const ChatMoviePayload({
    required this.movieId,
    required this.title,
    this.imageUrl,
    this.minimumAge,
    this.showtimeId,
    this.requestId,
  });

  factory ChatMoviePayload.fromJson(Map<String, dynamic> json) {
    return ChatMoviePayload(
      movieId: '${json['movieId'] ?? json['id'] ?? ''}',
      title: '${json['movieTitle'] ?? json['title'] ?? 'Película'}',
      imageUrl: json['imageUrl']?.toString() ?? json['posterUrl']?.toString(),
      minimumAge: int.tryParse('${json['minimumAge'] ?? ''}'),
      showtimeId: json['showtimeId']?.toString(),
      requestId:
          json['movieRequestId']?.toString() ?? json['requestId']?.toString(),
    );
  }

  final String movieId;
  final String title;
  final String? imageUrl;
  final int? minimumAge;
  final String? showtimeId;
  final String? requestId;
}

class BookingReceipt {
  const BookingReceipt({
    required this.publicCode,
    required this.business,
    required this.client,
    required this.bookingType,
    required this.status,
    required this.currency,
    this.bookingDate,
    this.total,
  });

  factory BookingReceipt.fromJson(Map<String, dynamic> json) {
    final business = json['business'];
    final client = json['client'];
    return BookingReceipt(
      publicCode: '${json['publicCode'] ?? ''}',
      business: _name(business),
      client: _name(client),
      bookingDate: DateTime.tryParse('${json['bookingDate'] ?? ''}'),
      bookingType: '${json['bookingType'] ?? ''}',
      status: '${json['status'] ?? ''}',
      total: _num(json['total'] ?? json['totalAmount']),
      currency: '${json['currency'] ?? ''}',
    );
  }

  final String publicCode;
  final String business;
  final String client;
  final DateTime? bookingDate;
  final String bookingType;
  final String status;
  final num? total;
  final String currency;
}

String _name(dynamic value) {
  if (value is Map) {
    return '${value['name'] ?? value['businessName'] ?? value['fullName'] ?? ''}';
  }
  return '${value ?? ''}';
}

double? _double(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value');

num? _num(dynamic value) => value is num ? value : num.tryParse('$value');
