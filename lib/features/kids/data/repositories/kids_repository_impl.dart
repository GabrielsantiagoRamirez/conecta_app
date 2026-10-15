import '../../../../core/errors/error_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/child_profile.dart';
import '../../domain/repositories/kids_repository.dart';
import '../datasources/kids_remote_datasource.dart';
import '../dtos/kids_requests.dart';

class KidsRepositoryImpl implements KidsRepository {
  const KidsRepositoryImpl(this._remoteDataSource);

  final KidsRemoteDataSource _remoteDataSource;

  @override
  Future<Result<List<ChildProfile>>> children() async {
    try {
      final items = await _remoteDataSource.children();
      return Success(items.map((item) => item.toDomain()).toList());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<ChildProfile>> child(String childId) async {
    try {
      return Success((await _remoteDataSource.child(childId)).toDomain());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<ChildProfile>> createChild(Map<String, dynamic> data) async {
    try {
      return Success((await _remoteDataSource.createChild(data)).toDomain());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<ChildProfile>> updateChild(
    String childId,
    Map<String, dynamic> data,
  ) async {
    try {
      return Success(
        (await _remoteDataSource.updateChild(childId, data)).toDomain(),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> deleteChild(String childId) async {
    try {
      await _remoteDataSource.deleteChild(childId);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> childOverview(String childId) async {
    try {
      final results = await Future.wait<dynamic>([
        _remoteDataSource.allowedCategories(childId),
        _remoteDataSource.allowedBusinesses(childId),
      ]);
      return Success({
        'allowedCategories': results[0],
        'allowedBusinesses': results[1],
      });
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> businessCandidates(
    String childId, {
    String? query,
    String? city,
    int? categoryId,
  }) async {
    try {
      return Success(
        await _remoteDataSource.businessCandidates(
          childId,
          query: query,
          city: city,
          categoryId: categoryId,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> categoryCandidates(String childId) async {
    try {
      return Success(await _remoteDataSource.categoryCandidates(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> allowedCategories(String childId) async {
    try {
      return Success(await _remoteDataSource.allowedCategories(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> saveAllowedCategories(
    String childId,
    List<int> categoryIds,
  ) async {
    try {
      await _remoteDataSource.saveAllowedCategories(childId, categoryIds);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> allowedBusinesses(String childId) async {
    try {
      return Success(await _remoteDataSource.allowedBusinesses(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> saveAllowedBusinesses(
    String childId,
    List<String> businessIds,
  ) async {
    try {
      await _remoteDataSource.saveAllowedBusinesses(childId, businessIds);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> addAllowedBusiness(String childId, int businessId) async {
    try {
      await _remoteDataSource.addAllowedBusiness(childId, businessId);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> spendingLimits(String childId) async {
    try {
      return Success(await _remoteDataSource.spendingLimits(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> childWallet(String childId) async {
    try {
      return Success(await _remoteDataSource.childWallet(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> updateSpendingLimits(
    String childId,
    Map<String, dynamic> data,
  ) async {
    try {
      return Success(
        await _remoteDataSource.updateSpendingLimits(childId, data),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> childWalletCards(String childId) async {
    try {
      return Success(await _remoteDataSource.childWalletCards(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> childWalletHistory(String childId) async {
    try {
      return Success(await _remoteDataSource.childWalletHistory(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> rechargeChildWallet({
    required String childId,
    required String cardId,
    required double amount,
    String? currency,
  }) async {
    try {
      return Success(
        await _remoteDataSource.rechargeChildWallet(
          childId: childId,
          cardId: cardId,
          amount: amount,
          currency: currency ?? 'COP',
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> createChildWalletCard({
    required String childId,
    required String displayName,
    String? currency,
  }) async {
    try {
      return Success(
        await _remoteDataSource.createChildWalletCard(
          childId: childId,
          displayName: displayName,
          currency: currency,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> childPaymentMethods(
    String childId,
  ) async {
    try {
      return Success(await _remoteDataSource.childPaymentMethods(childId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> saveChildPaymentSource({
    required String childId,
    String? cardId,
    bool usePrimaryCard = true,
  }) async {
    try {
      return Success(
        await _remoteDataSource.saveChildPaymentSource(
          childId: childId,
          cardId: cardId,
          usePrimaryCard: usePrimaryCard,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> payKidsBusiness({
    required String childProfileId,
    required String businessId,
    required double amount,
    String? walletCardId,
    String? idempotencyKey,
    String? currency,
  }) async {
    try {
      return Success(
        await _remoteDataSource.payKidsBusiness(
          childProfileId: childProfileId,
          businessId: businessId,
          amount: amount,
          currency: currency ?? 'COP',
          walletCardId: walletCardId,
          idempotencyKey: idempotencyKey,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<List<dynamic>>> payForMeRequests() async {
    try {
      return Success(await _remoteDataSource.payForMeRequests());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> approvePayForMeRequest(
    int requestId,
  ) async {
    try {
      return Success(await _remoteDataSource.approvePayForMeRequest(requestId));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> rejectPayForMeRequest(
    int requestId, {
    String? reason,
  }) async {
    try {
      await _remoteDataSource.rejectPayForMeRequest(requestId, reason: reason);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<ChildProfile>> linkChild({
    required String kidsPublicId,
    required int relationshipType,
    bool isPrimaryGuardian = false,
  }) async {
    try {
      return Success(
        (await _remoteDataSource.linkChild(
          LinkChildRequest(
            kidsPublicId: kidsPublicId,
            relationshipType: relationshipType,
            isPrimaryGuardian: isPrimaryGuardian,
          ),
        )).toDomain(),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<ChildProfile>> uploadChildPhoto({
    required String childId,
    required String path,
    required String fileName,
  }) async {
    try {
      final upload = await _remoteDataSource.uploadChildPhoto(
        childId: childId,
        path: path,
        fileName: fileName,
      );
      final profile = await _remoteDataSource.child(childId);
      final domain = profile.toDomain();
      final photoUrl = upload.photoUrl?.trim();
      if (photoUrl != null && photoUrl.isNotEmpty) {
        return Success(domain.copyWith(photoUrl: photoUrl));
      }
      return Success(domain);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> createKidAccount({
    required String childId,
    required String username,
    required String pin,
  }) async {
    try {
      return Success(
        await _remoteDataSource.createKidAccount(
          childId: childId,
          username: username,
          pin: pin,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> updateKidPin({
    required String childId,
    required String pin,
  }) async {
    try {
      await _remoteDataSource.updateKidPin(childId: childId, pin: pin);
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> associateChildNfc({
    required String childId,
    required String childWalletCardId,
    required String cardUid,
    required String label,
    String? holderFirstName,
    String? holderLastName,
    String? holderDocumentType,
    String? holderDocumentNumber,
    int? holderAge,
    String? holderGender,
  }) async {
    try {
      await _remoteDataSource.associateChildNfc(
        childId: childId,
        childWalletCardId: childWalletCardId,
        cardUid: cardUid,
        label: label,
        holderFirstName: holderFirstName,
        holderLastName: holderLastName,
        holderDocumentType: holderDocumentType,
        holderDocumentNumber: holderDocumentNumber,
        holderAge: holderAge,
        holderGender: holderGender,
      );
      return const Success<void>(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<String>> generateChildNfcPublicId({
    required String childId,
    required String cardId,
  }) async {
    try {
      final value = await _remoteDataSource.generateChildNfcPublicId(
        childId: childId,
        cardId: cardId,
      );
      return Success(value);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
