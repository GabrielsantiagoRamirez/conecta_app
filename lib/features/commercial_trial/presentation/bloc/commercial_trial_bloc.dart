import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../data/commercial_trial_repository.dart';

sealed class CommercialTrialEvent {
  const CommercialTrialEvent();
}

final class CommercialTrialStarted extends CommercialTrialEvent {
  const CommercialTrialStarted();
}

final class CommercialTrialSetCountry extends CommercialTrialEvent {
  const CommercialTrialSetCountry(this.country);

  final String country;
}

final class CommercialTrialSubmit extends CommercialTrialEvent {
  const CommercialTrialSubmit({
    required this.businessName,
    required this.tradeName,
    required this.commune,
    required this.taxId,
    required this.address,
    required this.phone,
    required this.contactName,
    required this.email,
  });

  final String businessName;
  final String tradeName;
  final String commune;
  final String taxId;
  final String address;
  final String phone;
  final String contactName;
  final String email;
}

class CommercialTrialState {
  const CommercialTrialState({
    this.country = 'CO',
    this.sending = false,
    this.doneMessage,
    this.notice,
    this.noticeSeq = 0,
  });

  final String country;
  final bool sending;
  final String? doneMessage;
  final String? notice;
  final int noticeSeq;

  CommercialTrialState copyWith({
    String? country,
    bool? sending,
    String? doneMessage,
    String? notice,
    int? noticeSeq,
    bool clearNotice = false,
  }) {
    return CommercialTrialState(
      country: country ?? this.country,
      sending: sending ?? this.sending,
      doneMessage: doneMessage ?? this.doneMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class CommercialTrialBloc
    extends Bloc<CommercialTrialEvent, CommercialTrialState> {
  CommercialTrialBloc(this._repository) : super(const CommercialTrialState()) {
    on<CommercialTrialStarted>(
      (_, emit) => emit(
        state.copyWith(country: CountryRegistration.defaultCountryCode()),
      ),
    );
    on<CommercialTrialSetCountry>(
      (event, emit) => emit(state.copyWith(country: event.country)),
    );
    on<CommercialTrialSubmit>(_onSubmit, transformer: droppable());
  }

  final CommercialTrialRepository _repository;

  Future<void> _onSubmit(
    CommercialTrialSubmit event,
    Emitter<CommercialTrialState> emit,
  ) async {
    emit(state.copyWith(sending: true, clearNotice: true));
    final result = await _repository.submit(
      businessName: event.businessName,
      tradeName: event.tradeName,
      countryCode: state.country,
      commune: event.commune,
      taxId: event.taxId,
      address: event.address,
      phone: event.phone,
      contactName: event.contactName,
      email: event.email,
    );
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(sending: false));
    result.when(
      success: (trial) => emit(
        state.copyWith(
          doneMessage:
              'Solicitud #${trial.id} recibida. Un ejecutivo te visita en 72 h si se aprueba. Esto no reemplaza el alta formal del comercio.',
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
