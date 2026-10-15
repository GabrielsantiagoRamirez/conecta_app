import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/media_repository.dart';

sealed class MediaImageEvent {
  const MediaImageEvent();
}

final class MediaImageLoad extends MediaImageEvent {
  const MediaImageLoad({required this.mediaId, required this.thumbnail});

  final String mediaId;
  final bool thumbnail;
}

class MediaImageState {
  const MediaImageState({this.loading = true, this.bytes});

  final bool loading;
  final Uint8List? bytes;
}

class MediaImageBloc extends Bloc<MediaImageEvent, MediaImageState> {
  MediaImageBloc(this._repository) : super(const MediaImageState()) {
    on<MediaImageLoad>(_onLoad);
  }

  final MediaRepository _repository;

  Future<void> _onLoad(
    MediaImageLoad event,
    Emitter<MediaImageState> emit,
  ) async {
    emit(const MediaImageState());
    final result = await _repository.download(
      event.mediaId,
      thumbnail: event.thumbnail,
    );
    if (isClosed || emit.isDone) return;
    emit(
      MediaImageState(
        loading: false,
        bytes: result.when(success: (value) => value, failure: (_) => null),
      ),
    );
  }
}
