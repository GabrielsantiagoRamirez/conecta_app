import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../data/booking_repository.dart';
import 'new_reservation_event.dart';
import 'new_reservation_state.dart';

export 'new_reservation_event.dart';

class NewReservationBloc
    extends Bloc<NewReservationEvent, NewReservationState> {
  NewReservationBloc(
    this._bookings, {
    required ProfileRepository profile,
    required LocationService location,
  }) : _profile = profile,
       _location = location,
       super(const NewReservationState()) {
    on<NewReservationLoad>(_onLoad, transformer: restartable());
  }

  final BookingRepository _bookings;
  final ProfileRepository _profile;
  final LocationService _location;

  Future<void> _onLoad(
    NewReservationLoad event,
    Emitter<NewReservationState> emit,
  ) async {
    emit(const NewReservationState(status: NewReservationStatus.loading));
    var countryCode = CountryRegistration.defaultCountryCode();
    var city = CountryRegistration.defaultContext().city;
    final profileResult = await _profile.getMe();
    if (isClosed || emit.isDone) return;
    profileResult.when(
      success: (profile) {
        final code = (profile.countryCode ?? '').trim().toUpperCase();
        final profileCity = (profile.city ?? '').trim();
        if (code.isNotEmpty) countryCode = code;
        city = profileCity.isNotEmpty
            ? profileCity
            : CountryRegistration.contextForCode(
                code.isNotEmpty ? code : countryCode,
              ).city;
      },
      failure: (_) {},
    );

    double? latitude;
    double? longitude;
    try {
      final location = await _location.currentLocation();
      latitude = location.latitude;
      longitude = location.longitude;
    } catch (_) {}
    if (isClosed || emit.isDone) return;

    final result = await _bookings.getReservableBusinesses(
      countryCode: countryCode,
      city: city,
      latitude: latitude,
      longitude: longitude,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        NewReservationState(
          status: items.isEmpty
              ? NewReservationStatus.empty
              : NewReservationStatus.loaded,
          items: items,
        ),
      ),
      failure: (error) => emit(
        NewReservationState(
          status: NewReservationStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
