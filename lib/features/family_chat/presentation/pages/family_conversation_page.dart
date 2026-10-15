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
import '../../../../core/widgets/membership_upgrade_dialog.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../chat/domain/entities/chat_message.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/presentation/widgets/chat_buttons_bar.dart';
import '../../../chat/presentation/widgets/chat_message_body.dart';
import '../../data/family_chat_repository.dart';
import '../bloc/family_conversation_bloc.dart';

class FamilyConversationPage extends StatelessWidget {
  const FamilyConversationPage({required this.conversation, super.key});
  final ChatConversation conversation;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FamilyConversationBloc(
        getIt<FamilyChatRepository>(),
        getIt<ChatRepository>(),
      )..add(FamilyConversationStarted(conversation.id)),
      child: _FamilyConversationView(conversation: conversation),
    );
  }
}

class _FamilyConversationView extends StatefulWidget {
  const _FamilyConversationView({required this.conversation});

  final ChatConversation conversation;

  @override
  State<_FamilyConversationView> createState() =>
      _FamilyConversationViewState();
}

class _FamilyConversationViewState extends State<_FamilyConversationView> {
  final _controller = TextEditingController();
  final _recorder = AudioRecorder();
  ChatMessage? _replyTo;
  bool _recording = false;
  DateTime? _voiceStartedAt;
  Object? _seenFailure;
  String? _seenValidation;

  @override
  void dispose() {
    _controller.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    final bloc = context.read<FamilyConversationBloc>();
    final done = bloc.stream.firstWhere(
      (state) => state.status != FamilyConversationStatus.loading,
    );
    bloc.add(FamilyConversationStarted(widget.conversation.id));
    return done;
  }

  Future<void> _sendText() async {
    final body = _controller.text.trim();
    final bloc = context.read<FamilyConversationBloc>();
    if (body.isEmpty || bloc.state.sending) return;
    final replyId = _replyTo?.id;
    final beforeNotice = bloc.state.noticeSeq;
    final settled = bloc.stream.firstWhere((state) => !state.sending);
    bloc.add(FamilyConversationSendText(body: body, replyToMessageId: replyId));
    try {
      final next = await settled;
      if (!mounted || next.noticeSeq != beforeNotice) return;
      _controller.clear();
      setState(() => _replyTo = null);
    } catch (_) {}
  }

  Future<void> _sendPicked({
    required String path,
    required String name,
    required String type,
    int? durationSeconds,
  }) async {
    if (type == 'File') {
      final size = File(path).lengthSync();
      if (size > ImageUploadValidator.maxVideoBytes) {
        _showMessage('El archivo supera los 25 MB.');
        return;
      }
    } else {
      final validationError = ImageUploadValidator.validate(
        path: path,
        fileName: name,
        allowVideo: true,
      );
      if (validationError != null) {
        _showMessage(validationError);
        return;
      }
    }
    final bloc = context.read<FamilyConversationBloc>();
    if (bloc.state.sending) return;
    final replyId = _replyTo?.id;
    final beforeNotice = bloc.state.noticeSeq;
    final settled = bloc.stream.firstWhere((state) => !state.sending);
    bloc.add(
      FamilyConversationSendMedia(
        path: path,
        fileName: name,
        type: type,
        durationSeconds: durationSeconds,
        replyToMessageId: replyId,
      ),
    );
    try {
      final next = await settled;
      if (!mounted || next.noticeSeq != beforeNotice) return;
      setState(() => _replyTo = null);
    } catch (_) {}
  }

  void _sendLocation() {
    final bloc = context.read<FamilyConversationBloc>();
    if (bloc.state.sending) return;
    bloc.add(const FamilyConversationSendLocation());
  }

  Future<void> _showAttachSheet() async {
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
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Cámara'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Video'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickVideo();
              },
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: const Text('Documento'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickFile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('Ubicación'),
              onTap: () {
                Navigator.pop(sheetContext);
                _sendLocation();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final media = source == ImageSource.camera
        ? await ImagePicker().pickImage(source: source, imageQuality: 90)
        : await ImagePicker().pickMedia();
    if (media == null || !mounted) return;
    await _sendPicked(
      path: media.path,
      name: media.name,
      type: ImageUploadValidator.isVideo(path: media.path, fileName: media.name)
          ? 'Video'
          : 'Image',
    );
  }

  Future<void> _pickVideo() async {
    final media = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (media == null || !mounted) return;
    await _sendPicked(path: media.path, name: media.name, type: 'Video');
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    final file = result?.files.single;
    if (file?.path == null || !mounted) return;
    await _sendPicked(path: file!.path!, name: file.name, type: 'File');
  }

  Future<void> _startVoice() async {
    final granted = await Permission.microphone.request();
    if (!granted.isGranted) return;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/ciervo-family-voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _voiceStartedAt = DateTime.now();
    if (mounted) setState(() => _recording = true);
  }

  Future<void> _stopVoice() async {
    if (!_recording) return;
    final started = _voiceStartedAt;
    final path = await _recorder.stop();
    _voiceStartedAt = null;
    if (mounted) setState(() => _recording = false);
    if (path == null || !mounted) return;
    final file = File(path);
    if (!file.existsSync()) return;
    final seconds = started == null
        ? null
        : DateTime.now().difference(started).inSeconds.clamp(1, 600);
    await _sendPicked(
      path: path,
      name: file.uri.pathSegments.last,
      type: 'Voice',
      durationSeconds: seconds,
    );
  }

  Future<void> _onLongPress(ChatMessage message) async {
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
                        context.read<FamilyConversationBloc>().add(
                          FamilyConversationToggleReaction(
                            messageId: message.id,
                            emoji: emoji,
                          ),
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
          ],
        ),
      ),
    );
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _onNotice(FamilyConversationState state) async {
    final failure = state.failure;
    final failureChanged = failure != null && !identical(failure, _seenFailure);
    final validation = state.validationMessage;
    final validationChanged =
        validation != null && validation != _seenValidation;
    _seenFailure = failure;
    _seenValidation = validation;
    if (failureChanged) {
      final handled = await handlePlanLimitError(context, failure);
      if (handled || !mounted) return;
      final message = state.errorMessage;
      if (message != null && message.isNotEmpty) {
        _showMessage(message);
      }
      return;
    }
    if (validationChanged) _showMessage(validation);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FamilyConversationBloc, FamilyConversationState>(
      listenWhen: (previous, current) =>
          previous.noticeSeq != current.noticeSeq,
      listener: (context, state) => _onNotice(state),
      builder: (context, state) {
        final loading =
            state.status == FamilyConversationStatus.initial ||
            state.status == FamilyConversationStatus.loading;
        if (loading) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.conversation.title)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (state.status == FamilyConversationStatus.failure) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.conversation.title)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  state.errorMessage ?? 'No pudimos abrir la conversación.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        final messages = state.messages;
        return Scaffold(
          appBar: AppBar(title: Text(widget.conversation.title)),
          body: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    ChatMessage? replied;
                    if (message.replyToMessageId != null) {
                      for (final item in messages) {
                        if (item.id == message.replyToMessageId) {
                          replied = item;
                          break;
                        }
                      }
                    }
                    return GestureDetector(
                      onLongPress: () => _onLongPress(message),
                      child: Align(
                        alignment: message.isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .82,
                          ),
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: message.isMine
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ChatMessageBody(
                            message: message,
                            repliedMessage: replied,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (widget.conversation.canSend)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChatButtonsBar(
                      buttons: state.chatButtons,
                      conversationId: widget.conversation.id,
                      enabled: !state.sending,
                      familyKidMode: state.isKidSession,
                      familyThread: true,
                      onActionCompleted: _reload,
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
                                  onPressed: state.sending
                                      ? null
                                      : _showAttachSheet,
                                  icon: const Icon(Icons.add_circle_outline),
                                  tooltip: 'Adjuntar',
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _controller,
                                    enabled: !state.sending,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _sendText(),
                                    decoration: const InputDecoration(
                                      hintText: 'Escribe un mensaje',
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onLongPressStart: state.sending
                                      ? null
                                      : (_) => _startVoice(),
                                  onLongPressEnd: (_) => _stopVoice(),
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
                                  onPressed: state.sending ? null : _sendText,
                                  icon: const Icon(Icons.send_rounded),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Esta conversación está cerrada y no acepta mensajes.',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
