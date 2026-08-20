// ignore_for_file: use_null_aware_elements

import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';

class KycSubmission {
  const KycSubmission({
    required this.status,
    this.id,
    this.documentType,
    this.documentNumber,
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
  });

  final String? id;
  final String status;
  final String? documentType;
  final String? documentNumber;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
}

class KycRepository {
  const KycRepository(this._client);

  final NetworkClient _client;

  Future<Result<KycSubmission?>> me() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/kyc/me');
    final raw = unwrapApiResponse(response.data);
    if (raw == null) return null;
    if (raw is List) {
      if (raw.isEmpty) return null;
      final first = raw.first;
      if (first is Map<String, dynamic>) return _fromJson(first);
      if (first is Map) return _fromJson(Map<String, dynamic>.from(first));
      return null;
    }
    if (raw is Map<String, dynamic>) {
      if (raw.isEmpty) return null;
      return _fromJson(raw);
    }
    if (raw is Map) return _fromJson(Map<String, dynamic>.from(raw));
    return null;
  });

  Future<Result<void>> submit({
    required String documentType,
    required String documentNumber,
    required String country,
    required int frontDocumentMediaId,
    int? backDocumentMediaId,
    int? selfieMediaId,
    String? notes,
    String subjectRole = 'Client',
  }) => _guard(() async {
    await _client.dio.post<dynamic>(
      '/api/kyc/submit',
      data: {
        'subjectRole': subjectRole,
        'documentType': documentType,
        'documentNumber': documentNumber,
        'country': country,
        'frontDocumentMediaId': frontDocumentMediaId,
        if (backDocumentMediaId != null)
          'backDocumentMediaId': backDocumentMediaId,
        if (selfieMediaId != null) 'selfieMediaId': selfieMediaId,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
  });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}

KycSubmission _fromJson(Map<String, dynamic> json) => KycSubmission(
  id: '${json['id'] ?? json['kycId'] ?? ''}',
  status: '${json['status'] ?? json['approvalStatus'] ?? 'NotSubmitted'}',
  documentType: _s(json['documentType']),
  documentNumber: _s(
    json['documentNumber'] ??
        json['documentNumberMasked'] ??
        json['identityDocument'],
  ),
  rejectionReason: _s(json['rejectionReason'] ?? json['reason']),
  submittedAt: DateTime.tryParse(
    '${json['submittedAt'] ?? json['createdAt'] ?? ''}',
  ),
  reviewedAt: DateTime.tryParse(
    '${json['reviewedAt'] ?? json['updatedAt'] ?? ''}',
  ),
);

String? _s(dynamic value) =>
    value == null || value.toString().isEmpty ? null : value.toString();
