// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../core/widgets/membership_upgrade_dialog.dart';
import '../../../memberships/presentation/bloc/membership_bloc.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../bloc/favorite_toggle_bloc.dart';

/// Marca un establecimiento como favorito.
class FavoriteCiervoButton extends StatelessWidget {
  const FavoriteCiervoButton({
    required this.businessId,
    this.initialValue = false,
    this.size = 39,
    this.onChanged,
    super.key,
  });

  final String businessId;
  final bool initialValue;
  final double size;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(businessId),
      create: (_) => FavoriteToggleBloc(getIt<FavoritesRepository>())
        ..add(
          FavoriteToggleSync(
            businessId: businessId,
            initialValue: initialValue,
          ),
        ),
      child: _FavoriteToggleView(
        businessId: businessId,
        initialValue: initialValue,
        size: size,
        onChanged: onChanged,
      ),
    );
  }
}

class _FavoriteToggleView extends StatefulWidget {
  const _FavoriteToggleView({
    required this.businessId,
    required this.initialValue,
    required this.size,
    this.onChanged,
  });

  final String businessId;
  final bool initialValue;
  final double size;
  final ValueChanged<bool>? onChanged;

  @override
  State<_FavoriteToggleView> createState() => _FavoriteToggleViewState();
}

class _FavoriteToggleViewState extends State<_FavoriteToggleView> {
  @override
  void didUpdateWidget(covariant _FavoriteToggleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.businessId != widget.businessId ||
        oldWidget.initialValue != widget.initialValue) {
      context.read<FavoriteToggleBloc>().add(
        FavoriteToggleSync(
          businessId: widget.businessId,
          initialValue: widget.initialValue,
        ),
      );
    }
  }

  void _toggle(FavoriteToggleState state) {
    if (state.busy || widget.businessId.isEmpty) return;
    var checkLimit = false;
    bool Function(int currentCount)? canAdd;
    if (!state.favorite) {
      final membership = context.read<MembershipBloc>().state;
      if (membership.isLoaded) {
        checkLimit = true;
        canAdd = membership.canAddFavorite;
      }
    }
    context.read<FavoriteToggleBloc>().add(
      FavoriteTogglePressed(
        businessId: widget.businessId,
        checkLimit: checkLimit,
        canAdd: canAdd,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FavoriteToggleBloc, FavoriteToggleState>(
      listenWhen: (previous, current) => previous.signal != current.signal,
      listener: (context, state) async {
        if (state.needsUpgrade) {
          context.read<FavoriteToggleBloc>().add(
            const FavoriteToggleClearUpgrade(),
          );
          await showMembershipUpgradeDialog(
            context,
            featureLabel: DisplayLabels.membershipFeatureLabel('favorites.max'),
          );
          return;
        }
        final error = state.actionError;
        if (error != null) {
          if (!await handlePlanLimitError(context, error) && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(UserErrorMessage.from(error))),
            );
          }
          return;
        }
        if (state.reportFavorite) {
          widget.onChanged?.call(state.favorite);
        }
        final notice = state.notice;
        if (notice != null && context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(notice)));
        }
      },
      builder: (context, state) {
        final favorite = state.favorite;
        return Material(
          color: Colors.black.withValues(alpha: 0.45),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: state.busy ? null : () => _toggle(state),
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Center(
                child: state.busy
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Tooltip(
                        message: favorite ? 'Quitar de favoritos' : 'Me gusta',
                        child: favorite
                            ? ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (bounds) => const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [AppColors.primary, AppColors.accent],
                                ).createShader(bounds),
                                child: Icon(
                                  Icons.favorite_rounded,
                                  size: widget.size * 0.57,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                Icons.favorite_border_rounded,
                                size: widget.size * 0.57,
                                color: Colors.white,
                              ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}
