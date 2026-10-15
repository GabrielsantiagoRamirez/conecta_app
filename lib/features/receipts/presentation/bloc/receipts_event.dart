sealed class ReceiptsEvent {
  const ReceiptsEvent();
}

final class ReceiptsLoad extends ReceiptsEvent {
  const ReceiptsLoad();
}

final class ReceiptsLoadDetail extends ReceiptsEvent {
  const ReceiptsLoadDetail(this.id);

  final String id;
}
