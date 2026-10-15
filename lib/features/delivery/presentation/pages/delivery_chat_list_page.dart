import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/delivery_chat_bloc.dart';
import 'delivery_chat_page.dart';

class DeliveryChatListPage extends StatelessWidget {
  const DeliveryChatListPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        DeliveryChatBloc(getIt<DeliveryRepository>())
          ..add(DeliveryChatListStarted()),
    child: const _DeliveryChatListView(),
  );
}

class _DeliveryChatListView extends StatelessWidget {
  const _DeliveryChatListView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat de entregas')),
      body: BlocBuilder<DeliveryChatBloc, DeliveryChatState>(
        builder: (context, state) {
          if (state.showListSpinner) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () {
              final completer = Completer<void>();
              context.read<DeliveryChatBloc>().add(
                DeliveryChatListStarted(
                  showLoading: false,
                  completer: completer,
                ),
              );
              return completer.future;
            },
            child: state.conversations.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (state.errorMessage != null) Text(state.errorMessage!),
                      const CiervoEmptyState(
                        title: 'Sin conversaciones de entregas',
                        description: 'Los chats de pedidos apareceran aqui.',
                        icon: Icons.forum_outlined,
                      ),
                    ],
                  )
                : ListView.builder(
                    itemCount: state.conversations.length,
                    itemBuilder: (context, index) {
                      final item = state.conversations[index];
                      final id =
                          '${item['id'] ?? item['conversationId'] ?? ''}';
                      final participants = item['participants'] is List
                          ? (item['participants'] as List)
                                .map(
                                  (entry) =>
                                      entry is Map ? entry['role'] : entry,
                                )
                                .join(', ')
                          : 'Cliente, negocio y domiciliario';
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.forum_outlined),
                        ),
                        title: Text(
                          '${item['title'] ?? 'Pedido ${item['orderId'] ?? ''}'}',
                        ),
                        subtitle: Text(participants),
                        trailing:
                            (int.tryParse('${item['unreadCount'] ?? 0}') ?? 0) >
                                0
                            ? Badge(label: Text('${item['unreadCount']}'))
                            : const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DeliveryChatPage(
                                conversationId: id,
                                title: item['title']?.toString(),
                              ),
                            ),
                          );
                          if (!context.mounted) return;
                          context.read<DeliveryChatBloc>().add(
                            DeliveryChatListStarted(showLoading: false),
                          );
                        },
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
