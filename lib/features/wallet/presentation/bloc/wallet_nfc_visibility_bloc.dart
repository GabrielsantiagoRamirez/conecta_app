import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../chat/domain/entities/chat_button.dart';
import '../../../chat/domain/repositories/chat_repository.dart';

sealed class WalletNfcVisibilityEvent {
  const WalletNfcVisibilityEvent();
}

final class WalletNfcVisibilityStarted extends WalletNfcVisibilityEvent {
  const WalletNfcVisibilityStarted();
}

class WalletNfcVisibilityState {
  const WalletNfcVisibilityState({this.legacyNfc = false});

  final bool legacyNfc;
}

class WalletNfcVisibilityBloc
    extends Bloc<WalletNfcVisibilityEvent, WalletNfcVisibilityState> {
  WalletNfcVisibilityBloc(this._repository)
    : super(const WalletNfcVisibilityState()) {
    on<WalletNfcVisibilityStarted>(_onStarted);
  }

  final ChatRepository _repository;

  Future<void> _onStarted(
    WalletNfcVisibilityStarted event,
    Emitter<WalletNfcVisibilityState> emit,
  ) async {
    final result = await _repository.buttons();
    if (isClosed || emit.isDone) return;
    final enabled = result.when(
      success: (buttons) => buttons.any(_isNfcButtonVisible),
      failure: (_) => false,
    );
    emit(WalletNfcVisibilityState(legacyNfc: enabled));
  }

  bool _isNfcButtonVisible(ChatButton button) {
    final code = button.code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
    return (code == 'nfc' || code == 'paynfc' || code == 'pagonfc') &&
        button.visibility.isVisible;
  }
}
