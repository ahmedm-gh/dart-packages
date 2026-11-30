part of 'event_box.dart';

int _nextObserverId = 0;

/// What [_observerFinalizer] needs to cancel an observer's subscriptions.
///
/// It must not reference the observer or its box, or neither could ever be
/// garbage collected.
final class _ObserverToken {
  final List<EventBoxSubscription> subs = [];
  _Log log;

  _ObserverToken(this.log);
}

final _observerFinalizer = Finalizer<_ObserverToken>((token) {
  final subs = token.subs;
  if (subs.isEmpty) return;

  final ids = <int>[];
  for (var i = 0; i < subs.length; i++) {
    final sub = subs[i];
    ids.add(sub.hashCode);
    sub.cancel();
  }

  token.log.report(
    EventBoxLeakedSubscriptionsError(ids),
    level: EventBoxLogLevel.warning,
    tag: '$_observerTag.finalizer',
  );
});

/// A mixin that provides automatic subscription tracking and cleanup
/// for listening to events on an [EventBox].
///
/// Register handlers with [onEventBox] and call [cancelEventBoxListeners]
/// when the object is disposed.
///
/// As a last resort, a finalizer cancels the subscriptions of an observer
/// that is garbage collected without cancelling, and reports an
/// [EventBoxLeakedSubscriptionsError]. It cannot run while a live box still
/// holds a handler that references the observer (any tear-off or closure
/// that uses `this`), so always cancel explicitly.
mixin EventBoxObserver {
  /// The [EventBox] instance to observe.
  EventBox get eventBox;

  /// The unique identifier of this observer.
  final int id = _nextObserverId++;

  _ObserverToken? _token;

  final Set<Type> _handlers = {};

  /// Emits an [event] to the observed [eventBox].
  void emitToEventBox<S extends Event>(S event, {bool sticky = false}) =>
      eventBox.emit(event, sticky: sticky);

  /// Registers a handler for events of type [S] on the observed [eventBox].
  /// See [EventBox.on] for [onError] and [sticky].
  ///
  /// The returned subscription can be cancelled on its own; after that, a
  /// new handler for [S] may be registered.
  ///
  /// Only one handler per event type is allowed; registering a second one
  /// throws an [EventBoxDuplicateHandlerError] (passed through the box's
  /// error mapper) in debug mode, when assertions are enabled.
  EventBoxSubscription onEventBox<S extends Event>(
    void Function(S event) onData, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool sticky = false,
  }) {
    final box = eventBox;

    assert(() {
      if (!_handlers.add(S)) {
        throw box.mapError(
          EventBoxDuplicateHandlerError(
            eventType: S,
            observerType: runtimeType,
          ),
        );
      }
      return true;
    }());

    var token = _token;
    if (token == null) {
      token = _token = _ObserverToken(box._log);
      _observerFinalizer.attach(this, token, detach: this);
    } else {
      token.log = box._log;
    }

    final sub = box.on<S>(onData, onError: onError, sticky: sticky);
    if (sub is! _HandlerSubscription<S>) return sub;

    // Locals only: this closure is reachable from the finalizer token and
    // must not capture the observer.
    final subs = token.subs..add(sub);
    final handlers = _handlers;
    sub._onCancel = () {
      subs.remove(sub);
      handlers.remove(S);
    };

    if (box._log.isDebug) {
      box._log.debug(
        'Subscription #${sub.hashCode} for $S added by $runtimeType',
        tag: _observerTag,
      );
    }
    return sub;
  }

  /// Cancels all event subscriptions registered via [onEventBox].
  void cancelEventBoxListeners() {
    _handlers.clear();
    final token = _token;
    if (token == null) return;

    _observerFinalizer.detach(this);
    _token = null;

    final subs = List.of(token.subs);
    token.subs.clear();
    final log = token.log;
    for (var i = 0; i < subs.length; i++) {
      final sub = subs[i];
      sub.cancel();
      if (log.isDebug) {
        log.debug(
          'Subscription #${sub.hashCode} cancelled by $runtimeType',
          tag: _observerTag,
        );
      }
    }
  }
}
