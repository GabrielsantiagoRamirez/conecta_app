import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/service_locator.dart';
import '../data/media_repository.dart';
import 'bloc/media_image_bloc.dart';

class AuthenticatedMediaImage extends StatelessWidget {
  const AuthenticatedMediaImage({
    required this.mediaId,
    this.thumbnail = false,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.errorWidget,
    super.key,
  });

  final String mediaId;
  final bool thumbnail;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey('$mediaId-$thumbnail'),
      create: (_) => MediaImageBloc(getIt<MediaRepository>())
        ..add(MediaImageLoad(mediaId: mediaId, thumbnail: thumbnail)),
      child: _AuthenticatedMediaImageView(
        fit: fit,
        width: width,
        height: height,
        errorWidget: errorWidget,
      ),
    );
  }
}

class _AuthenticatedMediaImageView extends StatelessWidget {
  const _AuthenticatedMediaImageView({
    required this.fit,
    this.width,
    this.height,
    this.errorWidget,
  });

  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MediaImageBloc, MediaImageState>(
      builder: (context, state) {
        final bytes = state.bytes;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
          );
        }
        if (state.loading) {
          return SizedBox(
            width: width,
            height: height,
            child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A1712), Color(0xFF0D0D0D)],
              ),
            ),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFC9A227),
              ),
            ),
          ),
        );
      }
      return errorWidget ??
          SizedBox(
            width: width,
            height: height,
            child: const Icon(Icons.broken_image_outlined),
          );
      },
    );
  }
}
