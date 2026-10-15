import 'package:dio/dio.dart';

import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';

class CommercialTrialResult {
  const CommercialTrialResult({
    required this.id,
    required this.businessName,
    required this.status,
    this.qrPayload,
    this.visitDueAt,
  });

  factory CommercialTrialResult.fromJson(Map<String, dynamic> json) =>
      CommercialTrialResult(
        id: int.tryParse('${json['id']}') ?? 0,
        businessName: '${json['businessName'] ?? ''}',
        status: '${json['status'] ?? ''}',
        qrPayload: json['qrPayload']?.toString(),
        visitDueAt: DateTime.tryParse('${json['visitDueAt'] ?? ''}'),
      );

  final int id;
  final String businessName;
  final String status;
  final String? qrPayload;
  final DateTime? visitDueAt;
}

class CommercialTrialRepository {
  const CommercialTrialRepository(this._client);
  final NetworkClient _client;

  Future<Result<CommercialTrialResult>> submit({
    required String businessName,
    String? tradeName,
    required String countryCode,
    String? commune,
    required String taxId,
    required String address,
    required String phone,
    String? contactName,
    String? email,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/commercial-trials',
      data: {
        'businessName': businessName.trim(),
        if (tradeName != null && tradeName.trim().isNotEmpty)
          'tradeName': tradeName.trim(),
        'countryCode': countryCode.trim().toUpperCase(),
        if (commune != null && commune.trim().isNotEmpty)
          'commune': commune.trim(),
        'taxId': taxId.trim(),
        'address': address.trim(),
        'phone': phone.trim(),
        if (contactName != null && contactName.trim().isNotEmpty)
          'contactName': contactName.trim(),
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
    );
    return CommercialTrialResult.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
