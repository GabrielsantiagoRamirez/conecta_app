import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../media/data/media_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'delivery_apply_event.dart';
import 'delivery_apply_state.dart';

export 'delivery_apply_event.dart';
export 'delivery_apply_state.dart';

class DeliveryApplyBloc extends Bloc<DeliveryApplyEvent, DeliveryApplyState> {
  DeliveryApplyBloc(
    this._repository, {
    required ProfileRepository profileRepository,
    required MediaRepository mediaRepository,
  }) : _profileRepository = profileRepository,
       _mediaRepository = mediaRepository,
       super(const DeliveryApplyState()) {
    on<DeliveryApplyStarted>(_onStarted, transformer: restartable());
    on<DeliveryApplySubmitted>(_onSubmitted, transformer: droppable());
  }

  final DeliveryRepository _repository;
  final ProfileRepository _profileRepository;
  final MediaRepository _mediaRepository;
  int _prefillNonce = 0;
  int _messageNonce = 0;

  Future<void> _onStarted(
    DeliveryApplyStarted event,
    Emitter<DeliveryApplyState> emit,
  ) async {
    final fallbackCountry = CountryRegistration.defaultCountryCode();
    final result = await _profileRepository.getMe();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (profile) {
        final country = (profile.countryCode ?? '').trim().toUpperCase();
        final resolved = country.isNotEmpty ? country : fallbackCountry;
        final options = CountryRegistration.adultDocumentOptions(resolved);
        final savedType = (profile.documentType ?? '').trim().toUpperCase();
        final matchedType = options
            .where((item) => item.code.toUpperCase() == savedType)
            .map((item) => item.code)
            .firstOrNull;
        emit(
          state.copyWith(
            loadingProfile: false,
            prefillNonce: ++_prefillNonce,
            prefill: DeliveryApplyPrefill(
              countryCode: resolved,
              documentType: matchedType ?? options.firstOrNull?.code,
              documentNumber: (profile.identityDocument ?? '').trim(),
              phone: profile.phone.trim(),
              birthDate: profile.birthDate,
            ),
          ),
        );
      },
      failure: (_) {
        final options = CountryRegistration.adultDocumentOptions(
          fallbackCountry,
        );
        emit(
          state.copyWith(
            loadingProfile: false,
            prefillNonce: ++_prefillNonce,
            prefill: DeliveryApplyPrefill(
              countryCode: fallbackCountry,
              documentType: options.firstOrNull?.code,
            ),
          ),
        );
      },
    );
  }

  Future<void> _onSubmitted(
    DeliveryApplySubmitted event,
    Emitter<DeliveryApplyState> emit,
  ) async {
    emit(state.copyWith(saving: true));
    final upload = await _mediaRepository.upload(
      path: event.vehiclePhotoPath,
      fileName: event.vehiclePhotoName,
    );
    if (isClosed || emit.isDone) return;
    String? vehicleMediaId;
    final failed = upload.when(
      success: (asset) {
        vehicleMediaId = asset.id;
        return false;
      },
      failure: (_) => true,
    );
    if (failed || vehicleMediaId == null) {
      _message(
        emit,
        'No pudimos subir la foto del vehículo. Intenta de nuevo.',
      );
      return;
    }

    final mediaId = int.tryParse(vehicleMediaId!);
    final birthDate = event.birthDate;
    final color = (event.color ?? '').trim();
    final payload = <String, dynamic>{
      'birthDate':
          '${birthDate.year}-${birthDate.month.toString().padLeft(2, '0')}-${birthDate.day.toString().padLeft(2, '0')}',
      'documentType': event.documentType,
      'documentNumber': event.documentNumber.trim(),
      'phone': event.phone.trim(),
      'vehicleType': event.vehicleType,
      'vehiclePhotoMediaId': mediaId ?? vehicleMediaId,
      'confirmsFrontShowsReadablePlate': true,
      if (event.needsPlate)
        'vehiclePlate': (event.plate ?? '').trim().toUpperCase(),
      if (event.needsBrandModel) ...{
        'vehicleBrand': (event.brand ?? '').trim(),
        'vehicleModel': (event.model ?? '').trim(),
      },
      if (color.isNotEmpty) 'vehicleColor': color,
    };

    final result = await _repository.apply(payload);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          saving: false,
          submitted: true,
          messageNonce: ++_messageNonce,
          message: 'Solicitud enviada correctamente.',
        ),
      ),
      failure: (error) => _message(emit, UserErrorMessage.from(error)),
    );
  }

  void _message(Emitter<DeliveryApplyState> emit, String text) {
    if (isClosed || emit.isDone) return;
    emit(
      state.copyWith(
        saving: false,
        messageNonce: ++_messageNonce,
        message: text,
      ),
    );
  }
}
