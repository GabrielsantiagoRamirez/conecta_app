import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/chat_location_card.dart';
import '../../domain/entities/chat_message.dart';
import 'chat_message_image.dart';
import 'chat_video_bubble.dart';
import 'chat_voice_note.dart';

class ChatMessageBody extends StatelessWidget {
  const ChatMessageBody({
    required this.message,
    this.repliedMessage,
    super.key,
  });

  final ChatMessage message;
  final ChatMessage? repliedMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.replyToMessageId != null) ...[
          _ReplyQuote(message: repliedMessage),
          const SizedBox(height: AppSpacing.xs),
        ],
        _content(context),
        if (message.safetyWarning != null &&
            message.safetyWarning!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            message.safetyWarning!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (message.reactions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            children: [
              for (final reaction in message.reactions)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: reaction.reactedByMe
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.18)
                        : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${reaction.emoji} ${reaction.count}'),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _content(BuildContext context) {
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
    if (message.isVoiceMessage) {
      return ChatVoiceNote(message: message);
    }
    if (message.isVideoMessage) {
      return ChatVideoBubble(message: message);
    }
    if (message.isImageMessage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChatMessageImage(
            message: message,
            width: message.isSticker ? 140 : 220,
            height: message.isSticker ? 140 : 160,
          ),
          if (message.body.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(message.body),
          ],
        ],
      );
    }
    if (message.isFileMessage) {
      return Row(
        children: [
          const Icon(Icons.attach_file),
          const SizedBox(width: 8),
          Expanded(child: Text(message.body.isEmpty ? 'Archivo' : message.body)),
        ],
      );
    }
    return Text(message.body);
  }
}

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({this.message});

  final ChatMessage? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: Theme.of(context).colorScheme.primary, width: 3),
        ),
      ),
      child: Text(
        message?.body.isNotEmpty == true
            ? message!.body
            : 'Mensaje citado',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall,
      ),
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
              errorBuilder: (_, _, _) => const Icon(Icons.movie_outlined, size: 44),
            ),
          )
        else
          const Icon(Icons.movie_outlined, size: 44),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(payload.title, style: Theme.of(context).textTheme.titleMedium),
              if (payload.minimumAge != null)
                Text('Edad mínima: ${payload.minimumAge} años'),
              const Text('Ver funciones y disponibilidad'),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.payload});
  final ChatSharePayload payload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(payload.title),
      Text(payload.shareType),
      if (payload.subtitle != null) Text(payload.subtitle!),
      if (payload.url != null)
        TextButton(
          onPressed: () => launchUrl(Uri.parse(payload.url!)),
          child: const Text('Abrir'),
        ),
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
      const Text('Pago'),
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
      const Text('Regalo'),
      Text(payload.giftType),
      Text('${payload.currency} ${payload.amount.toStringAsFixed(0)}'),
      if (payload.description != null) Text(payload.description!),
    ],
  );
}

const chatReactionEmojis = ['👍', '❤️', '😂', '🔥', '😮', '🙏'];
