class DeliveryChatState {
  const DeliveryChatState({
    this.loading = true,
    this.sending = false,
    this.hasMore = true,
    this.page = 1,
    this.conversations = const [],
    this.messages = const [],
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final bool loading;
  final bool sending;
  final bool hasMore;
  final int page;
  final List<Map<String, dynamic>> conversations;
  final List<Map<String, dynamic>> messages;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  bool get showListSpinner => loading && conversations.isEmpty;

  bool get showThreadSpinner => loading && messages.isEmpty;

  DeliveryChatState copyWith({
    bool? loading,
    bool? sending,
    bool? hasMore,
    int? page,
    List<Map<String, dynamic>>? conversations,
    List<Map<String, dynamic>>? messages,
    String? errorMessage,
    bool clearError = false,
    String? notice,
    int? noticeNonce,
  }) => DeliveryChatState(
    loading: loading ?? this.loading,
    sending: sending ?? this.sending,
    hasMore: hasMore ?? this.hasMore,
    page: page ?? this.page,
    conversations: conversations ?? this.conversations,
    messages: messages ?? this.messages,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    noticeNonce: noticeNonce ?? this.noticeNonce,
  );
}
