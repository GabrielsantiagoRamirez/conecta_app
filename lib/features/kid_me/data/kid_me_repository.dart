// ignore_for_file: duplicate_ignore, use_null_aware_elements

import 'package:dio/dio.dart';

import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';
import '../../../core/utils/idempotency_key.dart';
import '../../chat/data/dtos/chat_dtos.dart';
import '../../chat/domain/entities/chat_conversation.dart';
import '../../chat/domain/entities/chat_message.dart';
import '../domain/entities/kid_me_profile.dart';
import 'dtos/kid_me_profile_dto.dart';

class KidMeRepository {
  const KidMeRepository(this._client);

  final NetworkClient _client;

  Future<Result<Map<String, dynamic>>> home() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/kids/me/home');
    return unwrapApiMap(response.data);
  });

  Future<Result<Map<String, dynamic>>> wallet() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/kids/me/wallet');
    return unwrapApiMap(response.data);
  });

  Future<Result<Map<String, dynamic>>> settings() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/v1/kids/settings');
    return unwrapApiMap(response.data);
  });

  Future<Result<List<Map<String, dynamic>>>> allowedBusinesses({
    String? query,
    String? city,
    int? categoryId,
    int page = 1,
    int pageSize = 30,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/kids/me/allowed-businesses',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        // ignore: use_null_aware_elements
        if (categoryId != null) 'categoryId': categoryId,
        'page': page,
        'pageSize': pageSize,
      },
    );
    final value = unwrapApiResponse(response.data);
    if (value is List) {
      return value
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (value is Map && value['items'] is List) {
      return (value['items'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  });

  Future<Result<List<Map<String, dynamic>>>> searchCommerce({
    String? name,
    String? city,
    String? category,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/v1/commerce/search',
      queryParameters: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        if (category != null && category.trim().isNotEmpty)
          'category': category.trim(),
      },
    );
    final value = unwrapApiResponse(response.data);
    final items = value is List
        ? value
        : value is Map && value['items'] is List
        ? value['items'] as List
        : const <dynamic>[];
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  });

  Future<Result<KidMeProfile>> profile() async {
    final direct = await _guard(() async {
      final response = await _client.dio.get<dynamic>('/api/kids/me/profile');
      return KidMeProfileDto.fromJson(unwrapApiMap(response.data)).toDomain();
    });
    if (direct case Success(:final value) when _hasProfileContent(value)) {
      return direct;
    }
    final homeResult = await home();
    return homeResult.when(
      success: (data) => Success(KidMeProfileDto.fromHomeMap(data).toDomain()),
      failure: (_) => direct,
    );
  }

  bool _hasProfileContent(KidMeProfile profile) =>
      profile.firstName.isNotEmpty ||
      profile.displayName.isNotEmpty ||
      profile.ciervoUserCode.isNotEmpty;

  Future<Result<ChatConversation>> familyChat() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/kids/me/family-chat');
    return conversationFromJson(unwrapApiMap(response.data));
  });

  Future<Result<List<ChatMessage>>> messages(String conversationId) =>
      _guard(() async {
        final response = await _client.dio.get<dynamic>(
          '/api/family/conversations/$conversationId/messages',
        );
        return unwrapApiList(response.data)
            .whereType<Map>()
            .map((item) => messageFromJson(Map<String, dynamic>.from(item)))
            .toList();
      });

  Future<Result<void>> shareLocation({
    required double latitude,
    required double longitude,
  }) => _guard(() async {
    await _client.dio.post<void>(
      '/api/kids/me/location/share',
      data: {'latitude': latitude, 'longitude': longitude},
    );
  });

  Future<Result<List<Map<String, dynamic>>>> tutors() async {
    final result = await profile();
    return result.when(
      success: (profile) => Success(_guardiansAsMaps(profile.guardians)),
      failure: Failure.new,
    );
  }

  List<Map<String, dynamic>> _guardiansAsMaps(
    List<KidGuardianSummary> guardians,
  ) => guardians
      .map(
        (guardian) => {
          'displayName': guardian.displayName,
          'username': guardian.username,
          'ciervoUserCode': guardian.ciervoUserCode,
          'isPrimaryGuardian': guardian.isPrimary,
        },
      )
      .toList();

  Future<Result<Map<String, dynamic>>> updateDisplayName(String displayName) =>
      _guard(() async {
        final response = await _client.dio.patch<dynamic>(
          '/api/kids/me/profile',
          data: {'displayName': displayName.trim()},
        );
        return unwrapApiMap(response.data);
      });

  Future<Result<Map<String, dynamic>>> uploadPhoto({
    required String path,
    required String fileName,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/kids/me/photo',
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: fileName),
      }),
    );
    return unwrapApiMap(response.data);
  });

  Future<Result<Map<String, dynamic>>> requestPayForMe({
    required double amount,
    required String idempotencyKey,
    required int businessId,
    required double latitude,
    required double longitude,
    String? description,
    String? currency,
    String? payerCiervoUserCode,
    required int chatConversationId,
  }) => _guard(() async {
    final resolvedCurrency = currency ?? 'COP';
    final response = await _client.dio.post<dynamic>(
      '/api/v1/kids/payment-requests',
      data: {
        if (payerCiervoUserCode != null &&
            payerCiervoUserCode.trim().isNotEmpty)
          'payerCiervoUserCode': payerCiervoUserCode.trim(),
        'businessId': businessId,
        'amount': amount,
        'currency': resolvedCurrency,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'purpose': 'PayForMe',
        'idempotencyKey': idempotencyKey,
        'chatConversationId': chatConversationId,
        'latitude': latitude,
        'longitude': longitude,
      },
    );
    return unwrapApiMap(response.data);
  });

  Future<Result<List<Map<String, dynamic>>>> payForMeRequests() =>
      _guard(() async {
        final response = await _client.dio.get<dynamic>(
          '/api/v1/kids/payment-requests',
        );
        final value = unwrapApiResponse(response.data);
        if (value is List) {
          return value
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (value is Map && value['items'] is List) {
          return (value['items'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        return const [];
      });

  Future<Result<Map<String, dynamic>>> createNfcSession({
    required String businessId,
    required double amount,
    String? currency,
    String? description,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/kids/me/nfc/sessions',
      data: {
        'businessId': int.tryParse(businessId) ?? businessId,
        'amount': amount,
        if (currency != null) 'currency': currency,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'idempotencyKey': IdempotencyKey.generate('kid-nfc-session'),
      },
    );
    return unwrapApiMap(response.data);
  });

  Future<Result<Map<String, dynamic>>> nfcSession(int sessionId) =>
      _guard(() async {
        final response = await _client.dio.get<dynamic>(
          '/api/kids/me/nfc/sessions/$sessionId',
        );
        return unwrapApiMap(response.data);
      });

  Future<Result<T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Success(await run());
    } on DioException catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
