import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/loyalty_commerce.dart';

class LoyaltyRealtime {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  final _changes = StreamController<LoyaltyCampaignChanged>.broadcast();

  Stream<LoyaltyCampaignChanged> get changes => _changes.stream;

  Future<void> connect(String accessToken) async {
    await close();
    final uri = Uri.parse('wss://api.ciervo.club/hubs/loyalty').replace(
      queryParameters: {'access_token': accessToken},
    );
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    channel.sink.add('{"protocol":"json","version":1}\u001e');
    _subscription = channel.stream.listen(_onMessage, onError: (_) {});
  }

  void _onMessage(dynamic message) {
    final text = message is String
        ? message
        : utf8.decode(message as List<int>, allowMalformed: true);
    for (final frame in text.split('\u001e')) {
      if (frame.trim().isEmpty) continue;
      final decoded = jsonDecode(frame);
      if (decoded is! Map) continue;
      if (decoded['target'] != 'CampaignChanged') continue;
      final arguments = decoded['arguments'];
      if (arguments is! List || arguments.isEmpty || arguments.first is! Map) {
        continue;
      }
      final payload = Map<String, dynamic>.from(arguments.first as Map);
      _changes.add(
        LoyaltyCampaignChanged(
          businessId: int.tryParse('${payload['businessId']}') ?? 0,
          campaignId: int.tryParse('${payload['campaignId']}') ?? 0,
          catalogVersion: int.tryParse('${payload['catalogVersion']}') ?? 0,
          status: '${payload['status'] ?? ''}',
        ),
      );
    }
  }

  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  Future<void> dispose() async {
    await close();
    await _changes.close();
  }
}
