import 'dart:async';

import '../../domain/business_nfc_models.dart';

sealed class BusinessNfcEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class BusinessNfcValidateRequested extends BusinessNfcEvent {
  BusinessNfcValidateRequested(this.credential);

  final BusinessNfcCredential credential;
}

final class BusinessNfcChargeRequested extends BusinessNfcEvent {
  BusinessNfcChargeRequested({
    required this.credential,
    required this.idempotencyKey,
  });

  final BusinessNfcCredential credential;
  final String idempotencyKey;
}

final class BusinessNfcCleared extends BusinessNfcEvent {}
