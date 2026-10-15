import 'package:ciervo_clud/core/experience/experience_mode.dart';
import 'package:ciervo_clud/core/experience/experience_mode_bloc.dart';
import 'package:ciervo_clud/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromLocalTime maps day and night windows', () {
    expect(
      ExperienceModeX.fromLocalTime(DateTime(2026, 7, 16, 10)),
      ExperienceMode.day,
    );
    expect(
      ExperienceModeX.fromLocalTime(DateTime(2026, 7, 16, 20)),
      ExperienceMode.night,
    );
    expect(
      ExperienceModeX.fromLocalTime(DateTime(2026, 7, 16, 5)),
      ExperienceMode.night,
    );
  });

  test('fromValue parses 24h', () {
    expect(ExperienceModeX.fromValue('24h'), ExperienceMode.allDay);
    expect(ExperienceMode.allDay.apiValue, '24h');
  });

  test('restore remembers mode without selecting it for the session', () async {
    final storage = _MemorySecureStorage({'ciervo.experienceMode': 'day'});
    final bloc = ExperienceModeBloc(storage);

    await _dispatch(bloc, const ExperienceModeRestore());

    expect(bloc.state.mode, ExperienceMode.day);
    expect(bloc.state.hasSelection, isFalse);
    await bloc.close();
  });

  test('restore falls back to local time when nothing stored', () async {
    final storage = _MemorySecureStorage();
    final bloc = ExperienceModeBloc(storage);

    await _dispatch(bloc, const ExperienceModeRestore());

    expect(bloc.state.mode, ExperienceModeX.fromLocalTime());
    expect(bloc.state.hasSelection, isFalse);
    await bloc.close();
  });

  test('setMode selects and persists the chosen mode', () async {
    final storage = _MemorySecureStorage();
    final bloc = ExperienceModeBloc(storage);

    await _dispatch(bloc, const ExperienceModeSetMode(ExperienceMode.night));

    expect(bloc.state.mode, ExperienceMode.night);
    expect(bloc.state.hasSelection, isTrue);
    expect(await storage.read('ciervo.experienceMode'), 'night');
    await bloc.close();
  });

  test('setMode persists 24h', () async {
    final storage = _MemorySecureStorage();
    final bloc = ExperienceModeBloc(storage);

    await _dispatch(bloc, const ExperienceModeSetMode(ExperienceMode.allDay));

    expect(bloc.state.mode, ExperienceMode.allDay);
    expect(await storage.read('ciervo.experienceMode'), '24h');
    await bloc.close();
  });

  test(
    'previewMode cambia el look sin persistir ni confirmar sesión',
    () async {
      final storage = _MemorySecureStorage({'ciervo.experienceMode': 'night'});
      final bloc = ExperienceModeBloc(storage);
      await _dispatch(bloc, const ExperienceModeRestore());

      await _dispatch(
        bloc,
        const ExperienceModePreviewMode(ExperienceMode.day),
      );

      expect(bloc.state.mode, ExperienceMode.day);
      expect(bloc.state.hasSelection, isFalse);
      expect(await storage.read('ciervo.experienceMode'), 'night');
      await bloc.close();
    },
  );
}

Future<void> _dispatch(
  ExperienceModeBloc bloc,
  ExperienceModeEvent event,
) async {
  final pending = bloc.stream.first;
  bloc.add(event);
  await pending;
}

class _MemorySecureStorage implements SecureStorage {
  _MemorySecureStorage([Map<String, String>? values]) : _values = {...?values};

  final Map<String, String> _values;

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<void> deleteAll() async => _values.clear();

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}
