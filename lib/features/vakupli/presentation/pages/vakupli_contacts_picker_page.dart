import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/vakupli_repository.dart';
import '../bloc/vakupli_bloc.dart';
import '../bloc/vakupli_state.dart';

/// Selector de contactos nacionales Ciervo para invitar a Vaku.
class VakupliContactsPickerPage extends StatelessWidget {
  const VakupliContactsPickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          VakupliBloc(getIt<VakupliRepository>())
            ..add(const VakupliContactsRequested()),
      child: const _ContactsPickerView(),
    );
  }
}

class _ContactsPickerView extends StatefulWidget {
  const _ContactsPickerView();

  @override
  State<_ContactsPickerView> createState() => _ContactsPickerViewState();
}

class _ContactsPickerViewState extends State<_ContactsPickerView> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      context.read<VakupliBloc>().add(VakupliContactsRequested(query: value));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invitar contacto Ciervo')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Buscar',
                hintText: '@usuario, CIERVO-… o nombre',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _onQueryChanged,
            ),
          ),
          Expanded(
            child: BlocBuilder<VakupliBloc, VakupliState>(
              builder: (context, state) {
                if (state.contactsStatus == VakupliStatus.initial ||
                    state.contactsStatus == VakupliStatus.loading) {
                  return const CiervoLoadingState(itemCount: 5);
                }
                if (state.contactsStatus == VakupliStatus.failure) {
                  return CiervoErrorState(
                    title: 'No pudimos cargar contactos',
                    description: state.contactsError ?? 'Intenta nuevamente.',
                    onRetry: () => context.read<VakupliBloc>().add(
                      VakupliContactsRequested(query: _search.text),
                    ),
                  );
                }
                final items = state.contacts;
                if (items.isEmpty) {
                  return const CiervoEmptyState(
                    title: 'Sin contactos en tu país',
                    description:
                        'Solo puedes invitar usuarios Ciervo del mismo país. '
                        'Busca por @usuario o CIERVO ID.',
                    icon: Icons.public_off_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final contact = items[index];
                    return ListTile(
                      leading: CircleAvatar(child: Text(contact.initials)),
                      title: Text(contact.displayName),
                      subtitle: Text(
                        contact.subtitle.isEmpty
                            ? 'Usuario Ciervo'
                            : contact.subtitle,
                      ),
                      trailing: contact.isFavorite
                          ? const Icon(Icons.star, size: 18)
                          : const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.of(context).pop('${contact.userId}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
