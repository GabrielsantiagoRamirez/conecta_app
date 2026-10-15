import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/image_upload_validator.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../widgets/chat_button_handler.dart';
import '../widgets/chat_buttons_bar.dart';
import '../widgets/chat_forward_sheet.dart';
import '../widgets/chat_message_body.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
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
    create: (_) =>
        ChatBloc(getIt<ChatRepository>())..add(ChatOpen(conversationId)),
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
  final _composerFocus = FocusNode();
  final _scrollController = ScrollController();
  final _recorder = AudioRecorder();
  ChatMessage? _replyTo;
  bool _recording = false;
  DateTime? _voiceStartedAt;
  int _seenNoticeSeq = 0;
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_composerFocus.hasFocus) return;
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 160) {
        context.read<ChatBloc>().add(const ChatLoadMore());
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _composerFocus.dispose();
    _scrollController.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ChatBloc, ChatState>(
    listenWhen: (previous, next) =>
        previous.errorMessage != next.errorMessage ||
        previous.safetyWarning != next.safetyWarning ||
        previous.noticeSeq != next.noticeSeq,
    listener: (context, state) {
      final notice = state.notice;
      if (notice != null &&
          notice.isNotEmpty &&
          state.noticeSeq != _seenNoticeSeq) {
        _seenNoticeSeq = state.noticeSeq;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      }
      if (state.errorMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      }
      if (state.safetyWarning != null && state.safetyWarning!.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.safetyWarning!)),
        );
        context.read<ChatBloc>().add(const ChatClearSafetyWarning());
      }
    },
    builder: (context, state) => Scaffold(
      appBar: AppBar(
        title: Text(state.conversation?.title ?? widget.title ?? 'Chat'),
        actions: [
          if (state.conversation?.canReport == true)
            IconButton(
              tooltip: 'Reportar problema',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => _reportConversation(context),
            ),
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
                if (state.peerSecurityMessage != null &&
                    state.peerSecurityMessage!.trim().isNotEmpty)
                  Material(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Text(
                        state.peerSecurityMessage!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                if (state.conversation?.canSend == false)
                  Material(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Padding(
                      padding: EdgeInsets.all(AppSpacing.sm),
                      child: Text(
                        'Esta conversación es de solo lectura. Puedes consultar el historial y reportar un problema.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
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
                      ChatMessage? replied;
                      if (message.replyToMessageId != null) {
                        for (final item in state.messages) {
                          if (item.id == message.replyToMessageId) {
                            replied = item;
                            break;
                          }
                        }
                      }
                      return GestureDetector(
                        onLongPress: () => _onLongPress(context, message),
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
                                : ChatMessageBody(
                                    message: message,
                                    repliedMessage: replied,
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (state.conversation?.canSend == false)
                  const SizedBox.shrink()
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
                          child: Column(
                            children: [
                              if (_replyTo != null)
                                ListTile(
                                  dense: true,
                                  title: const Text('Respondiendo'),
                                  subtitle: Text(
                                    _replyTo!.body.isEmpty
                                        ? _replyTo!.messageType
                                        : _replyTo!.body,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () =>
                                        setState(() => _replyTo = null),
                                  ),
                                ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Adjuntar',
                                    onPressed: state.isSending
                                        ? null
                                        : () => _showAttachSheet(context),
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _controller,
                                      focusNode: _composerFocus,
                                      enabled: !state.isSending,
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (_) => _send(context),
                                      decoration: const InputDecoration(
                                        hintText: 'Escribe un mensaje',
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onLongPressStart: state.isSending
                                        ? null
                                        : (_) => _startVoice(),
                                    onLongPressEnd: (_) => _stopVoice(context),
                                    child: Icon(
                                      _recording
                                          ? Icons.mic
                                          : Icons.mic_none_outlined,
                                      color: _recording
                                          ? Theme.of(context).colorScheme.primary
                                          : null,
                                    ),
                                  ),
                                  IconButton.filled(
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
    final text = _controller.text;
    final bloc = context.read<ChatBloc>();
    final replyId = _replyTo?.id;
    if (bloc.state.conversation == null ||
        text.trim().isEmpty ||
        bloc.state.isSending) {
      return;
    }
    final before = bloc.state.messages.length;
    final settled = bloc.stream.firstWhere(
      (state) =>
          !state.isSending &&
          (state.messages.length > before || state.errorMessage != null),
    );
    bloc.add(ChatSend(text, replyToMessageId: replyId));
    final next = await settled;
    if (!mounted) return;
    if (next.messages.length > before && next.errorMessage == null) {
      _controller.clear();
      setState(() => _replyTo = null);
    }
  }

  Future<void> _onLongPress(BuildContext context, ChatMessage message) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                spacing: 12,
                children: [
                  for (final emoji in chatReactionEmojis)
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(sheetContext);
                        context.read<ChatBloc>().add(
                          ChatToggleReaction(message.id, emoji),
                        );
                      },
                      child: Text(emoji, style: const TextStyle(fontSize: 28)),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Responder'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _replyTo = message);
              },
            ),
            if (message.isMine)
              ListTile(
                leading: const Icon(Icons.forward),
                title: const Text('Reenviar'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showChatForwardSheet(
                    context,
                    message: message,
                    sourceConversationId: widget.conversationId,
                  );
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Reportar'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showReportSheet(
                    context,
                    targetType: ReportTargetType.chatMessage,
                    targetId: message.id,
                    subjectLabel: 'mensaje',
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAttachSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Galería'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickAndSendMedia(context, ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Cámara'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickAndSendMedia(context, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Video'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickVideo(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: const Text('Documento'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickFile(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('Ubicación'),
              onTap: () {
                Navigator.pop(sheetContext);
                _shareLocation(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndSendMedia(
    BuildContext context, [
    ImageSource source = ImageSource.gallery,
  ]) async {
    final media = source == ImageSource.camera
        ? await ImagePicker().pickImage(source: source, imageQuality: 90)
        : await ImagePicker().pickMedia();
    if (media == null || !context.mounted) return;
    await _sendPicked(
      context,
      path: media.path,
      name: media.name,
      type: ImageUploadValidator.isVideo(path: media.path, fileName: media.name)
          ? 'Video'
          : 'Image',
    );
  }

  Future<void> _pickVideo(BuildContext context) async {
    final media = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (media == null || !context.mounted) return;
    await _sendPicked(
      context,
      path: media.path,
      name: media.name,
      type: 'Video',
    );
  }

  Future<void> _pickFile(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles();
    final file = result?.files.single;
    if (file?.path == null || !context.mounted) return;
    await _sendPicked(
      context,
      path: file!.path!,
      name: file.name,
      type: 'File',
    );
  }

  Future<void> _sendPicked(
    BuildContext context, {
    required String path,
    required String name,
    required String type,
    int? durationSeconds,
  }) async {
    if (type == 'File') {
      final size = File(path).lengthSync();
      if (size > ImageUploadValidator.maxVideoBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El archivo supera los 25 MB.')),
        );
        return;
      }
    } else {
      final validationError = ImageUploadValidator.validate(
        path: path,
        fileName: name,
        allowVideo: true,
      );
      if (validationError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(validationError)));
        return;
      }
    }
    final bloc = context.read<ChatBloc>();
    if (bloc.state.conversation == null || bloc.state.isSending) return;
    final settled = bloc.stream.firstWhere((state) => !state.isSending);
    bloc.add(
      ChatSendMedia(
        path,
        name,
        type: type,
        durationSeconds: durationSeconds,
        replyToMessageId: _replyTo?.id,
      ),
    );
    await settled;
    if (mounted) setState(() => _replyTo = null);
  }

  Future<void> _startVoice() async {
    final granted = await Permission.microphone.request();
    if (!granted.isGranted) return;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/ciervo-voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _voiceStartedAt = DateTime.now();
    if (mounted) setState(() => _recording = true);
  }

  Future<void> _stopVoice(BuildContext context) async {
    if (!_recording) return;
    final started = _voiceStartedAt;
    final path = await _recorder.stop();
    _voiceStartedAt = null;
    if (mounted) setState(() => _recording = false);
    if (path == null || !context.mounted) return;
    final file = File(path);
    if (!file.existsSync()) return;
    final seconds = started == null
        ? null
        : DateTime.now().difference(started).inSeconds.clamp(1, 600);
    await _sendPicked(
      context,
      path: path,
      name: file.uri.pathSegments.last,
      type: 'Voice',
      durationSeconds: seconds,
    );
  }

  Future<void> _reportConversation(BuildContext context) async {
    final reason = await showModalBottomSheet<ReportReason>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Reportar problema')),
            for (final item in ReportReason.values)
              ListTile(
                title: Text(item.label),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      ),
    );
    if (reason == null || !context.mounted) return;
    context.read<ChatBloc>().add(
      ChatReport(
        conversationId: widget.conversationId,
        reason: reason.apiValue,
      ),
    );
  }

  void _shareLocation(BuildContext context) {
    context.read<ChatBloc>().add(const ChatShareCurrentLocation());
  }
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

