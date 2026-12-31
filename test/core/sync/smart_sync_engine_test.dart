import 'package:flutter_test/flutter_test.dart';
import 'package:ciervo_clud/core/storage/secure_storage.dart';
import 'package:ciervo_clud/core/sync/smart_sync_engine.dart';

class _MemoryStorage implements SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<void> deleteAll() async => values.clear();
}

void main() {
  test(
    'restores mode and prioritizes urgent events even in slow mode',
    () async {
      final storage = _MemoryStorage();
      final engine = SmartSyncEngine(storage);
      await engine.setMode(SmartSyncMode.slow);
      final restored = SmartSyncEngine(storage);
      await restored.restore();
      expect(restored.mode, SmartSyncMode.slow);
      expect(
        restored.intervalFor(SyncTopic.payment),
        const Duration(minutes: 3),
      );
      restored.signal(SyncTopic.payment, priority: SyncPriority.critical);
      expect(
        restored.intervalFor(SyncTopic.payment),
        const Duration(seconds: 45),
      );
      expect(
        restored.intervalFor(SyncTopic.discovery),
        const Duration(minutes: 3),
      );
      engine.dispose();
      restored.dispose();
    },
  );

  testWidgets('coalesces foreground events and stops in background', (
    tester,
  ) async {
    final engine = SmartSyncEngine(_MemoryStorage());
    var calls = 0;
    final unsubscribe = engine.subscribe(SyncTopic.discovery, () => calls++);
    engine.setForeground(true);
    engine.signal(SyncTopic.discovery);
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
    engine.setForeground(false);
    engine.signal(SyncTopic.discovery);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 1);
    unsubscribe();
    engine.dispose();
  });
}
