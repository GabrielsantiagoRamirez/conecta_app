import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import '../dtos/financial_history_item_dto.dart';

abstract interface class FinancialHistoryRemoteDataSource {
  Future<List<FinancialHistoryItemDto>> history({
    DateTime? from,
    DateTime? to,
    int? cardId,
  });
}

class DioFinancialHistoryRemoteDataSource
    implements FinancialHistoryRemoteDataSource {
  const DioFinancialHistoryRemoteDataSource(this._client);

  final NetworkClient _client;

  @override
  Future<List<FinancialHistoryItemDto>> history({
    DateTime? from,
    DateTime? to,
    int? cardId,
  }) async {
    final items = <FinancialHistoryItemDto>[];
    var page = 1;
    const pageSize = 100;
    while (page <= 20) {
      final response = await _client.dio.get<dynamic>(
        '/api/financial-history',
        queryParameters: {
          'page': page,
          'pageSize': pageSize,
          if (from != null) 'from': from.toUtc().toIso8601String(),
          if (to != null) 'to': to.toUtc().toIso8601String(),
          if (cardId != null) 'cardId': cardId,
        },
      );
      final payload = unwrapApiResponse(response.data);
      final batch = FinancialHistoryItemDto.listFrom(payload);
      items.addAll(batch);
      final total = payload is Map ? (payload['total'] as num?)?.toInt() : null;
      if (batch.length < pageSize) break;
      if (total != null && items.length >= total) break;
      page += 1;
    }
    return items;
  }
}
