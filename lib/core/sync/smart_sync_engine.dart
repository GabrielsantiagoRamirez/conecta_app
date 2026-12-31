import 'dart:async';

import 'package:flutter/foundation.dart';

import '../storage/secure_storage.dart';

/// Controls opportunistic foreground synchronization. The OS controls delivery
/// of push messages and background execution independently of this scheduler.
enum SmartSyncMode { automatic, fast, slow }

enum SyncPriority { low, normal, high, critical }

enum SyncTopic { discovery, chat, reservation, delivery, payment, profile }

class SmartSyncEngine extends ChangeNotifier {
  SmartSyncEngine(this._storage);

  static const _storageKey = 'transConecta.smartSync.mode';
  final SecureStorage _storage;
  final Map<SyncTopic, Set<VoidCallback>> _listeners = {};
  final Map<SyncTopic, Timer> _pending = {};
  final Map<SyncTopic, DateTime> _urgentUntil = {};
  final Map<SyncTopic, DateTime> _lastRun = {};
  Timer? _timer;
  bool _foreground = false;
  SmartSyncMode _mode = SmartSyncMode.automatic;
  bool _modeChanged = false;

  SmartSyncMode get mode => _mode;

  Future<void> restore() async {
    try {
      final value = await _storage.read(_storageKey);
      if (_modeChanged) return;
      _mode =
          SmartSyncMode.values.where((e) => e.name == value).firstOrNull ??
          SmartSyncMode.automatic;
      notifyListeners();
      _schedule();
    } catch (_) {
      // Storage may be unavailable during startup; retain the default.
    }
  }

  Future<void> setMode(SmartSyncMode mode) async {
    _modeChanged = true;
    _mode = mode;
    notifyListeners();
    _schedule();
    await _storage.write(_storageKey, mode.name);
  }

  /// Critical and high-priority events temporarily override slow mode.
  Duration intervalFor(SyncTopic topic, {DateTime? now}) {
    final urgent = _urgentUntil[topic]?.isAfter(now ?? DateTime.now()) ?? false;
    if (urgent || _mode == SmartSyncMode.fast) {
      return const Duration(seconds: 45);
    }
    return const Duration(minutes: 3);
  }

  VoidCallback subscribe(SyncTopic topic, VoidCallback callback) {
    final listeners = _listeners.putIfAbsent(topic, () => {});
    listeners.add(callback);
    _lastRun.putIfAbsent(topic, DateTime.now);
    _schedule();
    return () {
      listeners.remove(callback);
      if (listeners.isEmpty) {
        _listeners.remove(topic);
        _urgentUntil.remove(topic);
        _lastRun.remove(topic);
        _pending.remove(topic)?.cancel();
      }
      _schedule();
    };
  }

  void setForeground(bool foreground) {
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (!foreground) {
      for (final timer in _pending.values) {
        timer.cancel();
      }
      _pending.clear();
    } else {
      for (final topic in _listeners.keys.toList()) {
        signal(topic);
      }
    }
    _schedule();
  }

  /// Coalesces bursts of events. In background, refresh is deferred until
  /// foreground; push notifications retain their normal delivery behavior.
  void signal(SyncTopic topic, {SyncPriority priority = SyncPriority.normal}) {
    if (priority == SyncPriority.high || priority == SyncPriority.critical) {
      _urgentUntil[topic] = DateTime.now().add(const Duration(minutes: 2));
    }
    if (!_foreground || !_listeners.containsKey(topic)) return;
    _pending.putIfAbsent(
      topic,
      () => Timer(const Duration(seconds: 1), () {
        _pending.remove(topic);
        _emit(topic);
        _schedule();
      }),
    );
    _schedule();
  }

  void _emit(SyncTopic topic) {
    _lastRun[topic] = DateTime.now();
    for (final callback in [...?_listeners[topic]]) {
      callback();
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!_foreground || _listeners.isEmpty) return;
    final now = DateTime.now();
    final due = _listeners.keys
        .map(
          (topic) => (_lastRun[topic] ?? now).add(intervalFor(topic, now: now)),
        )
        .reduce((a, b) => a.isBefore(b) ? a : b);
    _timer = Timer(due.isAfter(now) ? due.difference(now) : Duration.zero, () {
      final tick = DateTime.now();
      for (final topic in _listeners.keys.toList()) {
        final next = (_lastRun[topic] ?? tick).add(
          intervalFor(topic, now: tick),
        );
        if (!next.isAfter(tick)) _emit(topic);
      }
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final timer in _pending.values) {
      timer.cancel();
    }
    super.dispose();
  }
}
