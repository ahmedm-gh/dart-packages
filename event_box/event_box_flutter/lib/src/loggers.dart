import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart' as foundation;

/// Flutter-specific [EventBoxLogger]s.
abstract final class EventBoxFlutterLoggers {
  /// Writes records with Flutter's `debugPrint`, which shows them in the
  /// `flutter run` console (unlike `dart:developer`'s `log`) and throttles
  /// long output.
  ///
  /// ```dart
  /// EventBox.globalLogger = EventBoxFlutterLoggers.debugPrint;
  /// ```
  static void debugPrint(EventBoxLogRecord record) {
    foundation.debugPrint(record.toString());
    if (record.error case final error?) {
      foundation.debugPrint('  error: $error');
    }
    if (record.stackTrace case final stackTrace?) {
      foundation.debugPrint(stackTrace.toString());
    }
  }
}
