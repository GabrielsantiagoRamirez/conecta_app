import '../../data/dtos/account_lookup_dto.dart';

enum AuthSubmissionStatus { idle, loading, success, failure }

class AuthState {
  const AuthState({
    this.status = AuthSubmissionStatus.idle,
    this.errorMessage,
    this.lookupLoading = false,
    this.lookup,
    this.lookupFailed = false,
    this.lookupSeq = 0,
    this.emailBusy = false,
    this.emailCodeSent = false,
    this.emailVerified = false,
    this.emailMessage,
    this.emailSuccess = false,
    this.emailSeq = 0,
  });

  final AuthSubmissionStatus status;
  final String? errorMessage;
  final bool lookupLoading;
  final AccountLookupResult? lookup;
  final bool lookupFailed;
  final int lookupSeq;
  final bool emailBusy;
  final bool emailCodeSent;
  final bool emailVerified;
  final String? emailMessage;
  final bool emailSuccess;
  final int emailSeq;

  bool get isLoading => status == AuthSubmissionStatus.loading;

  AuthState copyWith({
    AuthSubmissionStatus? status,
    String? errorMessage,
    bool clearError = false,
    bool? lookupLoading,
    AccountLookupResult? lookup,
    bool clearLookup = false,
    bool? lookupFailed,
    int? lookupSeq,
    bool? emailBusy,
    bool? emailCodeSent,
    bool? emailVerified,
    String? emailMessage,
    bool clearEmailMessage = false,
    bool? emailSuccess,
    int? emailSeq,
  }) {
    return AuthState(
      status: status ?? this.status,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      lookupLoading: lookupLoading ?? this.lookupLoading,
      lookup: clearLookup ? null : lookup ?? this.lookup,
      lookupFailed: lookupFailed ?? this.lookupFailed,
      lookupSeq: lookupSeq ?? this.lookupSeq,
      emailBusy: emailBusy ?? this.emailBusy,
      emailCodeSent: emailCodeSent ?? this.emailCodeSent,
      emailVerified: emailVerified ?? this.emailVerified,
      emailMessage: clearEmailMessage
          ? null
          : emailMessage ?? this.emailMessage,
      emailSuccess: emailSuccess ?? this.emailSuccess,
      emailSeq: emailSeq ?? this.emailSeq,
    );
  }
}
