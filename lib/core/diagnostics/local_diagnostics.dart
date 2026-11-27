import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/tracking/store.dart';

enum DiagnosticEvent {
  launch,
  clockIn,
  clockOut,
  breakStarted,
  breakEnded,
  exportSaved,
  flutterError,
  platformError,
}

class LocalDiagnostics {
  LocalDiagnostics(this.store);
  final WorkStore store;
  bool enabled = false;

  void install() {
    final previousFlutter = FlutterError.onError;
    final previousPlatform = PlatformDispatcher.instance.onError;
    FlutterError.onError = (details) {
      record(DiagnosticEvent.flutterError);
      if (kDebugMode) previousFlutter?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      record(DiagnosticEvent.platformError);
      return kDebugMode ? previousPlatform?.call(error, stack) ?? false : true;
    };
  }

  void record(DiagnosticEvent event) {
    if (!enabled) return;
    unawaited(store.incrementDiagnostic(event.name).catchError((Object _) {}));
  }
}
