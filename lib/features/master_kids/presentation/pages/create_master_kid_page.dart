import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../bloc/create_master_kid_bloc.dart';

class CreateMasterKidPage extends StatelessWidget {
  const CreateMasterKidPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          CreateMasterKidBloc(getIt<MasterKidsRepository>())
            ..add(const CreateMasterKidStarted()),
      child: const _CreateMasterKidView(),
    );
  }
}

class _CreateMasterKidView extends StatefulWidget {
  const _CreateMasterKidView();

  @override
  State<_CreateMasterKidView> createState() => _CreateMasterKidViewState();
}

class _CreateMasterKidViewState extends State<_CreateMasterKidView> {
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _repeatPin = TextEditingController();
  DateTime? _birthDate;
  String? _localError;

  @override
  void dispose() {
    _pin.clear();
    _repeatPin.clear();
    _name.dispose();
    _username.dispose();
    _pin.dispose();
    _repeatPin.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final username = _username.text.trim();
    final pin = _pin.text;
    if (name.isEmpty || username.isEmpty || username.length > 50) {
      setState(() => _localError = 'Completa nombre y usuario.');
      return;
    }
    if (pin.length < 4 || pin.length > 12 || pin != _repeatPin.text) {
      setState(
        () =>
            _localError = 'El PIN debe tener entre 4 y 12 dígitos y coincidir.',
      );
      return;
    }
    setState(() => _localError = null);
    context.read<CreateMasterKidBloc>().add(
      CreateMasterKidSubmitted(
        name: name,
        birthDate: _birthDate,
        username: username,
        pin: pin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CreateMasterKidBloc, CreateMasterKidState>(
      listenWhen: (previous, current) =>
          previous.submissionNonce != current.submissionNonce,
      listener: (context, state) {
        _pin.clear();
        _repeatPin.clear();
        final kidId = state.createdKidId;
        if (kidId != null && mounted) Navigator.pop(context, kidId);
      },
      builder: (context, state) {
        final busy = state.busy;
        final error = _localError ?? state.error;
        return Scaffold(
          appBar: AppBar(title: const Text('Crear perfil Kids')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de nacimiento'),
                subtitle: Text(
                  _birthDate == null
                      ? 'Opcional'
                      : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                ),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: busy
                    ? null
                    : () async {
                        final selected = await showDatePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                          initialDate: _birthDate ?? DateTime.now(),
                        );
                        if (selected != null) {
                          setState(() => _birthDate = selected);
                        }
                      },
              ),
              TextField(
                controller: _username,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Usuario Kids'),
              ),
              TextField(
                controller: _pin,
                obscureText: true,
                enableSuggestions: false,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'PIN'),
              ),
              TextField(
                controller: _repeatPin,
                obscureText: true,
                enableSuggestions: false,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Repetir PIN'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : _submit,
                child: const Text('Crear perfil y acceso'),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(error),
                ),
            ],
          ),
        );
      },
    );
  }
}
