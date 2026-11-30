part of 'event_box.dart';

const _eventBoxTag = 'EventBox';
const _observerTag = 'EventBoxObserver';

/// The severity of an [EventBoxLogRecord], and the threshold set by
/// [EventBox.globalLogLevel] or a box's `logLevel`.
enum EventBoxLogLevel {
  /// Routine operations: emits, subscriptions and cancellations.
  debug(500),

  /// Recoverable misuse, such as leaked subscriptions.
  warning(900),

  /// Failures and rejected operations, such as a throwing listener or
  /// emitting on a destroyed box.
  error(1000),

  /// Disables logging. Only meaningful as a threshold.
  off(2000);

  const EventBoxLogLevel(this.value);

  /// The numeric level, compatible with `dart:developer` and `package:logging`.
  final int value;
}

/// A single log record produced by [EventBox] or [EventBoxObserver].
final class EventBoxLogRecord {
  /// The severity of the record.
  final EventBoxLogLevel level;

  /// A human-readable description of what happened.
  final String message;

  /// The component that produced the record, such as `EventBox` or
  /// `EventBoxObserver`.
  final String tag;

  /// The error behind the record, already passed through the error mapper.
  /// `null` for debug records.
  final Object? error;

  /// The stack trace of [error], when available.
  final StackTrace? stackTrace;

  /// Creates a log record.
  const EventBoxLogRecord({
    required this.level,
    required this.message,
    required this.tag,
    this.error,
    this.stackTrace,
  });

  @override
  String toString() => '[$tag] ${level.name.toUpperCase()}: $message';
}

/// The signature of a logger: receives every record at or above the
/// effective log level.
typedef EventBoxLogger = void Function(EventBoxLogRecord record);

/// Ready-made [EventBoxLogger]s.
abstract final class EventBoxLoggers {
  /// Writes records with `dart:developer`'s `log`, which shows them in
  /// DevTools and the IDE debug console. This is the default logger.
  static void developer(EventBoxLogRecord record) {
    dev.log(
      record.message,
      name: record.tag,
      level: record.level.value,
      error: record.error,
      stackTrace: record.stackTrace,
    );
  }

  /// Writes records to standard output with `print`.
  static void console(EventBoxLogRecord record) {
    print(record);
    if (record.error case final error?) print('  error: $error');
    if (record.stackTrace case final stackTrace?) print(stackTrace);
  }

  /// Discards every record.
  static void silent(EventBoxLogRecord record) {}
}

/// Logging settings of one box: its own overrides, resolved against the
/// global settings at the time of use.
///
/// Also captured by [EventBoxObserver]'s finalizer, which must not reference
/// the box itself.
final class _Log {
  final EventBoxLogLevel? _level;
  final EventBoxLogger? _logger;
  final EventBoxErrorMapper? _mapper;

  const _Log(this._level, this._logger, this._mapper);

  EventBoxLogLevel get level => _level ?? EventBox.globalLogLevel;
  EventBoxLogger get logger => _logger ?? EventBox.globalLogger;
  EventBoxErrorMapper? get mapper => _mapper ?? EventBox.globalErrorMapper;

  /// Whether debug records are enabled; checked on hot paths before building
  /// a message.
  bool get isDebug => identical(level, EventBoxLogLevel.debug);

  bool enabled(EventBoxLogLevel level) => level.value >= this.level.value;

  Object mapError(EventBoxError error) => mapper?.call(error) ?? error;

  void debug(String message, {String tag = _eventBoxTag}) =>
      log(EventBoxLogLevel.debug, message, tag: tag);

  void log(
    EventBoxLogLevel level,
    String message, {
    String tag = _eventBoxTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!enabled(level)) return;
    logger(
      EventBoxLogRecord(
        level: level,
        message: message,
        tag: tag,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }

  /// Logs [error] at [level], after passing it through the error mapper.
  void report(
    EventBoxError error, {
    EventBoxLogLevel level = EventBoxLogLevel.error,
    String tag = _eventBoxTag,
    StackTrace? stackTrace,
  }) {
    if (!enabled(level)) return;
    log(
      level,
      error.message,
      tag: tag,
      error: mapError(error),
      stackTrace: stackTrace,
    );
  }

  void reportClosed(EventBoxOperation operation) {
    if (!enabled(EventBoxLogLevel.error)) return;
    report(EventBoxClosedError(operation), stackTrace: StackTrace.current);
  }
}
