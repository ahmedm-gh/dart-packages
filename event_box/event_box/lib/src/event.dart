part of 'event_box.dart';

/// An abstract base class for all events emitted on an [EventBox].
///
/// Events should be immutable; give subclasses `final` fields and a `const`
/// constructor where possible.
abstract class Event {
  /// Default const constructor for subclasses.
  const Event();

  /// A log message representing this event.
  String get logMessage => runtimeType.toString();

  @override
  String toString() => logMessage;
}
