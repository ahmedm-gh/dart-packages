part of 'event_box.dart';

/// Converts an [EventBoxError] into the error object your app works with.
///
/// Return `null` to keep the default [EventBoxError] for that case.
typedef EventBoxErrorMapper = Object? Function(EventBoxError error);

/// An operation that can be rejected by a destroyed [EventBox].
enum EventBoxOperation {
  /// [EventBox.emit].
  emit,

  /// [EventBox.on] or [EventBox.events].
  listen,
}

/// The base class of every error reported by [EventBox] and
/// [EventBoxObserver].
///
/// The class is sealed, so a `switch` over its subclasses is checked for
/// exhaustiveness, which makes it easy to write an [EventBoxErrorMapper].
sealed class EventBoxError extends Error {
  /// A human-readable description of the error.
  final String message;

  EventBoxError(this.message);

  @override
  String toString() => message;
}

/// An operation was attempted on an [EventBox] that has been destroyed.
final class EventBoxClosedError extends EventBoxError {
  /// The rejected operation.
  final EventBoxOperation operation;

  /// Creates an error for the rejected [operation].
  EventBoxClosedError(this.operation)
      : super('Cannot ${operation.name} on a destroyed EventBox.');
}

/// A handler registered with [EventBox.on] threw while handling [event], and
/// no `onError` callback was given.
final class EventBoxListenerError extends EventBoxError {
  /// The event that was being handled.
  final Event event;

  /// The object the handler threw.
  final Object cause;

  /// The stack trace of [cause].
  final StackTrace causeStackTrace;

  /// Creates an error for a handler of [event] that threw [cause].
  EventBoxListenerError(this.event, this.cause, this.causeStackTrace)
      : super('A listener of ${event.logMessage} threw: $cause');
}

/// [EventBoxObserver.onEventBox] was called twice for the same event type on
/// the same observer.
final class EventBoxDuplicateHandlerError extends EventBoxError {
  /// The event type that already had a handler.
  final Type eventType;

  /// The runtime type of the observer.
  final Type observerType;

  /// Creates an error for a second [eventType] handler on [observerType].
  EventBoxDuplicateHandlerError({
    required this.eventType,
    required this.observerType,
  }) : super(
          'onEventBox<$eventType> was called multiple times on $observerType. '
          'There should only be a single event handler per event type.',
        );
}

/// An [EventBoxObserver] was garbage collected without calling
/// [EventBoxObserver.cancelEventBoxListeners]; its subscriptions were
/// cancelled by a finalizer.
final class EventBoxLeakedSubscriptionsError extends EventBoxError {
  /// The hash codes of the leaked subscriptions.
  final List<int> subscriptionIds;

  /// Creates an error for the leaked [subscriptionIds].
  EventBoxLeakedSubscriptionsError(List<int> subscriptionIds)
      : subscriptionIds = List.unmodifiable(subscriptionIds),
        super(
          'Leaked ${subscriptionIds.length} subscription(s). '
          'Call cancelEventBoxListeners() before the object is disposed.\n'
          'Subscription(s) [${subscriptionIds.map((id) => '#$id').join(', ')}] '
          'cancelled by finalizer.',
        );
}
