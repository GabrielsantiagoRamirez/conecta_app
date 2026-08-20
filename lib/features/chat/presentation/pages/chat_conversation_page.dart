import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/image_upload_validator.dart';
import '../../../../shared/widgets/chat_location_card.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../media/presentation/authenticated_media_image.dart';
import '../widgets/chat_button_handler.dart';
import '../widgets/chat_buttons_bar.dart';
import '../widgets/chat_forward_sheet.dart';
import '../widgets/chat_message_image.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../cubit/chat_cubit.dart';
import '../cubit/chat_state.dart';
import '../../../safety/data/models/safety_models.dart';
import '../../../safety/presentation/widgets/safety_sheets.dart';

class ChatConversationPage extends StatelessWidget {
  const ChatConversationPage({
    required this.conversationId,
    this.title,
    super.key,
  });
  final String conversationId;
  final String? title;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => ChatCubit(getIt<ChatRepository>())..open(conversationId),
    child: _ConversationView(title: title, conversationId: conversationId),
  );
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({this.title, required this.conversationId});
  final String? title;
  final String conversationId;
  @override
  State<_ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<_ConversationView> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 160) {
        context.read<ChatCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ChatCubit, ChatState>(
    listener: (context, state) {
      if (state.errorMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      }
    },
    builder: (context, state) => Scaffold(
      appBar: AppBar(
        title: Text(state.conversation?.title ?? widget.title ?? 'Chat'),
        actions: [
          if (state.conversation?.isDirect == true ||
              state.conversation?.businessId != null)
            IconButton(
              tooltip: 'Seguridad',
              icon: const Icon(Icons.more_vert),
              onPressed: () => showSafetyOptionsSheet(
                context,
                title: 'Opciones de seguridad',
                contentType: state.conversation?.businessId != null
                    ? ReportTargetType.business
                    : null,
                contentId: state.conversation?.businessId?.toString(),
                userId: state.conversation?.peerUserId,
                userDisplayName: state.conversation?.title,
                onActionCompleted: () => Navigator.of(context).maybePop(),
              ),
            ),
          IconButton(
            tooltip: 'Acciones del chat',
            icon: const Icon(Icons.apps_outlined),
            onPressed: state.conversation?.canSend == false
                ? null
                : () => showChatButtonsSheet(
                    context,
                    buttons: state.chatButtons,
                    conversationId: widget.conversationId,
                    businessId: state.conversation?.businessId,
                    businessName: state.conversation?.title,
                  ),
          ),
        ],
      ),
      body: state.status == ChatStatus.loading
          ? const CiervoBrandLoader(message: 'Abriendo chat')
          : state.status == ChatStatus.failure && state.messages.isEmpty
          ? CiervoErrorState(
              title: 'No pudimos abrir el chat',
              description: state.errorMessage ?? 'Intenta nuevamente.',
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount:
                        state.messages.length + (state.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == state.messages.length) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final message = state.messages[index];
                      return GestureDetector(
                        onLongPress: () {
                          if (!message.isMine) {
                            showReportSheet(
                              context,
                              targetType: ReportTargetType.chatMessage,
                              targetId: message.id,
                              subjectLabel: 'mensaje',
                            );
                            return;
                          }
                          showChatForwardSheet(
                            context,
                            message: message,
                            sourceConversationId: widget.conversationId,
                          );
                        },
                        child: Align(
                          alignment: message.isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .78,
                            ),
                            decoration: BoxDecoration(
                              color: message.isMine
                                  ? Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer
                                  : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: message.bookingReceipt != null
                                ? _BookingReceiptCard(
                                    receipt: message.bookingReceipt!,
                                  )
                                : _MessageContent(message: message),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (state.conversation?.canSend == false)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'Esta conversacion esta cerrada y no acepta mensajes.',
                    ),
                  )
                else
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ChatButtonsBar(
                        buttons: state.chatButtons,
                        conversationId: widget.conversationId,
                        enabled: !state.isSending,
                        businessId: state.conversation?.businessId,
                        businessName: state.conversation?.title,
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  enabled: !state.isSending,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _send(context),
                                  decoration: const InputDecoration(
                                    hintText: 'Escribe un mensaje',
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Compartir ubicacion',
                                onPressed: state.isSending
                                    ? null
                                    : () => _shareLocation(context),
                                icon: const Icon(Icons.location_on_outlined),
                              ),
                              IconButton(
                                tooltip: 'Enviar foto o video',
                                onPressed: state.isSending
                                    ? null
                                    : () => _pickAndSendMedia(context),
                                icon: const Icon(Icons.perm_media_outlined),
                              ),
                              IconButton(
                                onPressed: state.isSending
                                    ? null
                                    : () => _send(context),
                                icon: state.isSending
                                    ? const SizedBox.square(
                                        dimension: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
    ),
  );

  Future<void> _send(BuildContext context) async {
    final sent = await context.read<ChatCubit>().send(_controller.text);
    if (sent) _controller.clear();
  }

  Future<void> _pickAndSendMedia(BuildContext context) async {
    final media = await ImagePicker().pickMedia();
    if (media == null || !context.mounted) return;
    final validationError = ImageUploadValidator.validate(
      path: media.path,
      fileName: media.name,
      allowVideo: true,
    );
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    context.read<ChatCubit>().sendMedia(media.path, media.name);
  }

  Future<void> _shareLocation(BuildContext context) async {
    try {
      final location = await getIt<LocationService>().currentLocation();
      if (!context.mounted) return;
      await context.read<ChatCubit>().sendLocation(
        latitude: location.latitude,
        longitude: location.longitude,
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos obtener tu ubicacion.')),
      );
    }
  }
}

class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    if (message.moviePayload != null) {
      return _MovieShareCard(payload: message.moviePayload!);
    }
    if (message.sharePayload != null) {
      return _ShareCard(payload: message.sharePayload!);
    }
    if (message.paymentPayload != null) {
      return _PaymentCard(payload: message.paymentPayload!);
    }
    if (message.giftPayload != null) {
      return _GiftCard(payload: message.giftPayload!);
    }
    if (message.locationPayload != null) {
      return ChatLocationCard(payload: message.locationPayload!);
    }
    if (message.isVideoMessage) {
      return _ChatVideoTile(message: message);
    }
    if (message.isImageMessage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChatMessageImage(message: message),
          if (message.body.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(message.body),
          ],
        ],
      );
    }
    final attachment = message.attachmentUrl;
    if (attachment == null || attachment.isEmpty) return Text(message.body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (attachment.startsWith('http'))
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              attachment,
              width: 220,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AuthenticatedMediaImage(
              mediaId: attachment,
              thumbnail: true,
              width: 220,
              height: 160,
              errorWidget: const SizedBox(
                width: 220,
                height: 120,
                child: Center(child: Icon(Icons.attach_file)),
              ),
            ),
          ),
        if (message.body.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(message.body),
        ],
      ],
    );
  }
}

class _MovieShareCard extends StatelessWidget {
  const _MovieShareCard({required this.payload});

  final ChatMoviePayload payload;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: payload.movieId.isEmpty
        ? null
        : () => context.push(
            payload.requestId?.isNotEmpty == true
                ? '/movie-requests/${payload.requestId}'
                : '/movies/${payload.movieId}/showtimes',
          ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (payload.imageUrl?.startsWith('http') == true)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                payload.imageUrl!,
                width: 56,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.movie_outlined, size: 44),
              ),
            )
          else
            const Icon(Icons.movie_outlined, size: 44),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  payload.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (payload.minimumAge != null)
                  Text('Edad mínima: ${payload.minimumAge} años'),
                const SizedBox(height: AppSpacing.xs),
                const Text('Ver funciones y disponibilidad'),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );
}

class _BookingReceiptCard extends StatelessWidget {
  const _BookingReceiptCard({required this.receipt});
  final BookingReceipt receipt;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          const Icon(Icons.receipt_long_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              receipt.publicCode,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
      const Divider(),
      _line('Negocio', receipt.business),
      _line('Cliente', receipt.client),
      _line(
        'Fecha',
        receipt.bookingDate?.toLocal().toString().substring(0, 16) ??
            'Sin informacion',
      ),
      _line('Tipo', receipt.bookingType),
      _line('Estado', receipt.status),
      _line(
        'Total',
        receipt.total == null
            ? 'Por definir'
            : '${receipt.total} ${receipt.currency}',
      ),
    ],
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Text('$label: $value'),
  );
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.payload});
  final ChatSharePayload payload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Icon(Icons.share_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(payload.title)),
        ],
      ),
      Text(payload.shareType),
      if (payload.subtitle != null) Text(payload.subtitle!),
    ],
  );
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payload});
  final ChatPaymentPayload payload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.payments_outlined, size: 20),
          SizedBox(width: 8),
          Text('Pago'),
        ],
      ),
      Text('${payload.currency} ${payload.amount.toStringAsFixed(0)}'),
      Text('Estado: ${DisplayLabels.bookingStatus(payload.status)}'),
      if (payload.description != null) Text(payload.description!),
    ],
  );
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({required this.payload});
  final ChatGiftPayload payload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.card_giftcard_outlined, size: 20),
          SizedBox(width: 8),
          Text('Regalo'),
        ],
      ),
      Text(payload.giftType),
      Text('${payload.currency} ${payload.amount.toStringAsFixed(0)}'),
      if (payload.description != null) Text(payload.description!),
    ],
  );
}

class _ChatVideoTile extends StatelessWidget {
  const _ChatVideoTile({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final url = message.resolvedImageUrl;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: url == null
            ? null
            : () => launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              ),
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 220,
          height: 140,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.play_circle_fill,
                size: 48,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 8),
              const Text('Video'),
              if (message.body.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(message.body, textAlign: TextAlign.center),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
