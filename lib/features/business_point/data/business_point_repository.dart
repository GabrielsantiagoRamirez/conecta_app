import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';
import '../domain/business_point_models.dart';

class BusinessPointRepository {
  const BusinessPointRepository(this._client);

  final NetworkClient _client;

  Future<Result<List<BusinessPointClub>>> myBusinesses() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/businesses');
    return unwrapApiList(response.data).whereType<Map>().map((raw) {
      final json = Map<String, dynamic>.from(raw);
      return BusinessPointClub(
        id: _int(json['id'] ?? json['businessId'] ?? json['clubId']),
        name: _string(json['name'] ?? json['businessName'], fallback: 'Comercio'),
      );
    }).where((item) => item.id > 0).toList();
  });

  Future<Result<PointTerminalList>> terminals(int businessId) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/businesses/$businessId/point/terminals',
    );
    return _terminalList(unwrapApiMap(response.data));
  });

  Future<Result<PointOrder>> createOrder({
    required int businessId,
    required String terminalId,
    required int amount,
    required String currency,
    required String idempotencyKey,
    String? description,
    String printOnTerminal = 'seller_ticket',
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/businesses/$businessId/point/orders',
      data: {
        'terminalId': terminalId,
        'amount': amount,
        'currency': currency,
        'idempotencyKey': idempotencyKey,
        'printOnTerminal': printOnTerminal,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
    return _order(unwrapApiMap(response.data));
  });

  Future<Result<PointOrder>> getOrder({
    required int businessId,
    required int orderId,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/businesses/$businessId/point/orders/$orderId',
    );
    return _order(unwrapApiMap(response.data));
  });

  Future<Result<PointOrder>> cancelOrder({
    required int businessId,
    required int orderId,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/businesses/$businessId/point/orders/$orderId/cancel',
    );
    return _order(unwrapApiMap(response.data));
  });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}

PointTerminalList _terminalList(Map<String, dynamic> json) {
  final items = json['terminals'];
  return PointTerminalList(
    countryCode: _string(json['countryCode'], fallback: 'CL'),
    currency: _string(json['currency'], fallback: 'CLP'),
    syncedAt: DateTime.tryParse('${json['syncedAt'] ?? ''}'),
    terminals: items is List
        ? items
              .whereType<Map>()
              .map((raw) => _terminal(Map<String, dynamic>.from(raw)))
              .toList()
        : const [],
  );
}

PointTerminal _terminal(Map<String, dynamic> json) => PointTerminal(
  terminalId: _string(json['terminalId'] ?? json['id']),
  operatingMode: _string(json['operatingMode']),
  canCharge: json['canCharge'] == true,
  posId: json['posId'] is num ? (json['posId'] as num).toInt() : null,
  storeId: _nullable(json['storeId']),
  externalPosId: _nullable(json['externalPosId']),
  lastSyncedAt: DateTime.tryParse('${json['lastSyncedAt'] ?? ''}'),
);

PointOrder _order(Map<String, dynamic> json) => PointOrder(
  id: _int(json['id']),
  paymentIntentId: _int(json['paymentIntentId']),
  businessId: _int(json['businessId']),
  terminalId: _string(json['terminalId']),
  amount: _num(json['amount']),
  currency: _string(json['currency'], fallback: 'CLP'),
  status: _string(json['status']),
  externalReference: _string(json['externalReference']),
  mercadoPagoOrderId: _nullable(json['mercadoPagoOrderId']),
  mercadoPagoPaymentId: _nullable(json['mercadoPagoPaymentId']),
  countryCode: _nullable(json['countryCode']),
  statusDetail: _nullable(json['statusDetail']),
  paymentIntentStatus: _nullable(json['paymentIntentStatus']),
  description: _nullable(json['description']),
  createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}'),
  processedAt: DateTime.tryParse('${json['processedAt'] ?? ''}'),
);

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

double _num(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

String _string(dynamic value, {String fallback = ''}) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return fallback;
  return text;
}

String? _nullable(dynamic value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return text;
}
