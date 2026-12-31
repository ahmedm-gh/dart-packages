library;

import 'dart:async';
import 'dart:collection';
import 'dart:developer' as dev;

part 'errors.dart';
part 'event.dart';
part 'logging.dart';
part 'observer.dart';
part 'subscription.dart';

/// Inspects every event before it is dispatched.
///
/// Return the event to pass it on, a different event to replace it, or
/// `null` to drop it. Interceptors run in the order they were added.
typedef EventBoxInterceptor = Event? Function(Event event);

/// The handlers and stream registered for one exact event type [S].
final class _TypeEntry<S extends Event> {
  final EventBox _box;

  /// Direct handlers and their callbacks, index-aligned. Both lists are
  /// copy-on-write, so handlers can be added or cancelled while they are
  /// being iterated.
  ///
  /// [_callbacks] is kept separately because calling a plain
  /// `List<void Function(S)>` element avoids the covariance check of reading
  /// a generic function-typed field, which roughly halves dispatch time.
  List<_HandlerSubscription<S>> _handlers = const [];
  List<void Function(S event)> _callbacks = const [];

  /// The broadcast controller behind [EventBox.events], created on demand.
  StreamController<S>? _controller;

  /// Whether this entry takes part in dispatch. Becomes `true` with the first
  /// handler or stream listener, so a bare `events<S>()` call does not
  /// invalidate the dispatch cache.
  bool _live = false;

  /// Whether [_controller] is delivering an event right now.
  bool _firing = false;

  /// Events emitted by a stream listener of this type while [_firing]; a
  /// synchronous controller cannot fire re-entrantly.
  ListQueue<S>? _queue;

  _TypeEntry(this._box);

  bool matches(Event event) => event is S;

  void _goLive() {
    if (_live) return;
    _live = true;
    _box._dispatchCache.clear();
  }

  Stream<S> get stream {
    final controller = _controller ??= StreamController<S>.broadcast(
      onListen: _goLive,
      sync: true,
    );
    return controller.stream;
  }

  _HandlerSubscription<S> add(
    void Function(S event) onData,
    void Function(Object error, StackTrace stackTrace)? onError,
  ) {
    final sub = _HandlerSubscription<S>(this, onData, onError);
    _handlers = [..._handlers, sub];
    _callbacks = [..._callbacks, onData];
    _goLive();
    return sub;
  }

  void remove(_HandlerSubscription<S> sub) {
    final index = _handlers.indexOf(sub);
    if (index < 0) return;
    _handlers = [..._handlers]..removeAt(index);
    _callbacks = [..._callbacks]..removeAt(index);
  }

  void deliver(Event event) {
    final s = event as S;
    final box = _box;

    final handlers = _handlers;
    final callbacks = _callbacks;
    for (var i = 0; i < callbacks.length; i++) {
      // Cancelled during this dispatch: still in this snapshot.
      if (!handlers[i]._active) continue;
      try {
        callbacks[i](s);
      } catch (error, stackTrace) {
        box._handleListenerError(
          handlers[i]._onError,
          event,
          error,
          stackTrace,
        );
      }
      if (box._isClosed) return;
    }

    final controller = _controller;
    if (controller == null || !controller.hasListener) return;

    if (_firing) {
      (_queue ??= ListQueue<S>()).add(s);
      return;
    }

    _firing = true;
    try {
      controller.add(s);
      final queue = _queue;
      while (queue != null && queue.isNotEmpty && !box._isClosed) {
        controller.add(queue.removeFirst());
      }
    } finally {
      _firing = false;
      _queue?.clear();
    }
  }

  /// Delivers [event] to [sub] alone (used for sticky events).
  void deliverTo(_HandlerSubscription<S> sub, S event) {
    if (!sub._active) return;
    try {
      sub._onData(event);
    } catch (error, stackTrace) {
      _box._handleListenerError(sub._onError, event, error, stackTrace);
    }
  }

  /// Deactivates every handler and returns the controller to close, if any.
  StreamController<S>? dispose() {
    final handlers = _handlers;
    _handlers = const [];
    _callbacks = const [];
    for (var i = 0; i < handlers.length; i++) {
      handlers[i]._close();
    }
    return _controller;
  }
}

/// A high-performance event box that routes events by type with polymorphic
/// caching and synchronous dispatch.
///
/// Listen with [on] (fastest, direct callbacks) or [events] (a [Stream]).
/// Listening to a type `S` also receives every subtype of `S`, and listening
/// to [Event] itself receives every event emitted on the box.
class EventBox {
  /// The minimum level of records logged by boxes that do not set their own
  /// `logLevel`.
  ///
  /// Defaults to [EventBoxLogLevel.warning]: misuse is reported, routine
  /// operations are not. Set [EventBoxLogLevel.debug] to trace every emit and
  /// subscription, or [EventBoxLogLevel.off] to silence logging.
  static EventBoxLogLevel globalLogLevel = EventBoxLogLevel.warning;

  /// The logger used by boxes that do not set their own `logger`.
  ///
  /// Defaults to [EventBoxLoggers.developer]. Use one of the other
  /// [EventBoxLoggers] or any `void Function(EventBoxLogRecord)`.
  static EventBoxLogger globalLogger = EventBoxLoggers.developer;

  /// The error mapper used by boxes that do not set their own `errorMapper`.
  ///
  /// `null` (the default) keeps the [EventBoxError]s.
  static EventBoxErrorMapper? globalErrorMapper;

  /// Whether events are delivered synchronously, inside [emit].
  ///
  /// When `false`, each emit is delivered in a microtask, in emit order.
  final bool sync;

  final _Log _log;

  bool _isClosed = false;

  /// Creates a new [EventBox].
  ///
  /// [logLevel], [logger] and [errorMapper] override [globalLogLevel],
  /// [globalLogger] and [globalErrorMapper] for this box only.
  /// [interceptors] are applied to every emitted event; see [addInterceptor].
  EventBox({
    this.sync = true,
    EventBoxLogLevel? logLevel,
    EventBoxLogger? logger,
    EventBoxErrorMapper? errorMapper,
    Iterable<EventBoxInterceptor> interceptors = const [],
  })  : _log = _Log(logLevel, logger, errorMapper),
        _interceptors = List.unmodifiable(interceptors);

  /// The effective minimum log level of this box.
  EventBoxLogLevel get logLevel => _log.level;

  /// The effective logger of this box.
  EventBoxLogger get logger => _log.logger;

  /// The effective error mapper of this box, or `null` for default errors.
  EventBoxErrorMapper? get errorMapper => _log.mapper;

  /// Passes [error] through [errorMapper], falling back to [error] itself
  /// when there is no mapper or it returns `null`.
  Object mapError(EventBoxError error) => _log.mapError(error);

  /// Entries indexed by exact event type.
  final Map<Type, _TypeEntry<Event>> _entries = {};

  /// Fast-path cache mapping concrete event runtime types to matching entries.
  final Map<Type, List<_TypeEntry<Event>>> _dispatchCache = {};

  /// Copy-on-write, so interceptors can be changed during an emit.
  List<EventBoxInterceptor> _interceptors;

  /// The latest sticky event of each runtime type, oldest first.
  final Map<Type, Event> _sticky = {};

  /// Number of deliveries currently on the stack (listeners may re-emit).
  int _dispatchDepth = 0;

  /// Controllers whose closing was deferred because [destroy] was called
  /// during dispatch: a synchronous controller cannot close while firing.
  List<StreamController<Event>>? _pendingClose;

  // ---------------------------------------------------------------------------
  // Emitting
  // ---------------------------------------------------------------------------

  /// Emits [event] to all listeners of its type and supertypes, after
  /// running it through the interceptors.
  ///
  /// When [sticky] is `true`, the event is also kept as the latest sticky
  /// event of its runtime type and delivered to listeners that subscribe
  /// later with `sticky: true`.
  ///
  /// Emitting on a destroyed box does nothing and reports an
  /// [EventBoxClosedError].
  void emit(Event event, {bool sticky = false}) {
    if (_isClosed) {
      _log.reportClosed(EventBoxOperation.emit);
      return;
    }

    var current = event;
    final interceptors = _interceptors;
    for (var i = 0; i < interceptors.length; i++) {
      final next = interceptors[i](current);
      if (next == null) {
        if (_log.isDebug) _log.debug('Dropped $current (interceptor)');
        return;
      }
      current = next;
    }

    if (sticky) {
      // Re-insert so iteration order stays oldest → newest.
      _sticky.remove(current.runtimeType);
      _sticky[current.runtimeType] = current;
    }

    if (_log.isDebug) _log.debug('Emitted $current');

    // 1. Fast path: cached list of matching entries (O(1) lookup)
    final matching =
        _dispatchCache[current.runtimeType] ?? _resolveEntries(current);
    if (matching.isEmpty) return;

    if (sync) {
      _deliver(matching, current);
    } else {
      final e = current;
      scheduleMicrotask(() => _deliver(matching, e));
    }
  }

  /// Slow path: resolves and caches the entries matching the concrete runtime
  /// type of [event].
  List<_TypeEntry<Event>> _resolveEntries(Event event) {
    final matching = <_TypeEntry<Event>>[
      for (final entry in _entries.values)
        if (entry._live && entry.matches(event)) entry,
    ];
    return _dispatchCache[event.runtimeType] = matching;
  }

  void _deliver(List<_TypeEntry<Event>> matching, Event event) {
    if (_isClosed) return;
    _dispatchDepth++;
    try {
      for (var i = 0; i < matching.length; i++) {
        matching[i].deliver(event);
        // A listener may destroy the box while this event is being delivered.
        if (_isClosed) break;
      }
    } finally {
      if (--_dispatchDepth == 0) {
        final pending = _pendingClose;
        if (pending != null) {
          _pendingClose = null;
          _closeAll(pending);
        }
      }
    }
  }

  void _handleListenerError(
    void Function(Object error, StackTrace stackTrace)? onError,
    Event event,
    Object error,
    StackTrace stackTrace,
  ) {
    if (onError != null) {
      onError(error, stackTrace);
      return;
    }
    _log.report(
      EventBoxListenerError(event, error, stackTrace),
      stackTrace: stackTrace,
    );
    Zone.current.handleUncaughtError(error, stackTrace);
  }

  // ---------------------------------------------------------------------------
  // Listening
  // ---------------------------------------------------------------------------

  _TypeEntry<S> _entry<S extends Event>() =>
      (_entries[S] ??= _TypeEntry<S>(this)) as _TypeEntry<S>;

  /// Calls [onData] with every event of type [S] and its subtypes. This is
  /// the fastest way to listen.
  ///
  /// If [onData] throws, [onError] is called. Without [onError], the error is
  /// logged as an [EventBoxListenerError] and forwarded to the current
  /// [Zone]'s uncaught error handler, like a stream listener's error. Either
  /// way, the remaining listeners still receive the event.
  ///
  /// When [sticky] is `true`, the latest sticky event matching [S] (if any)
  /// is delivered to [onData] right away.
  ///
  /// On a destroyed box this returns an inactive subscription.
  EventBoxSubscription on<S extends Event>(
    void Function(S event) onData, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool sticky = false,
  }) {
    if (_isClosed) {
      _log.reportClosed(EventBoxOperation.listen);
      return const _ClosedSubscription();
    }

    final entry = _entry<S>();
    final sub = entry.add(onData, onError);

    if (sticky) {
      final last = stickyEvent<S>();
      if (last != null) {
        if (sync) {
          entry.deliverTo(sub, last);
        } else {
          scheduleMicrotask(() => entry.deliverTo(sub, last));
        }
      }
    }
    return sub;
  }

  /// Returns a broadcast stream of events of type [S] and its subtypes.
  ///
  /// Use `events<Event>()` to receive every event. When [sticky] is `true`,
  /// each new listener first receives the latest sticky event matching [S];
  /// sticky streams always deliver asynchronously (use [on] with
  /// `sticky: true` for synchronous delivery).
  ///
  /// On a destroyed box this returns an empty stream.
  Stream<S> events<S extends Event>({bool sticky = false}) {
    if (_isClosed) {
      _log.reportClosed(EventBoxOperation.listen);
      return Stream<S>.empty();
    }

    if (!sticky) return _entry<S>().stream;

    return Stream<S>.multi((controller) {
      final last = stickyEvent<S>();
      if (last != null) controller.add(last);
      if (_isClosed) {
        controller.close();
        return;
      }
      final sub = _entry<S>().add(controller.add, controller.addError);
      sub._onClose = controller.close;
      controller.onCancel = sub.cancel;
    }, isBroadcast: true);
  }

  // ---------------------------------------------------------------------------
  // Sticky events
  // ---------------------------------------------------------------------------

  /// The latest sticky event of type [S] or one of its subtypes, or `null`.
  S? stickyEvent<S extends Event>() {
    S? latest;
    for (final event in _sticky.values) {
      if (event is S) latest = event;
    }
    return latest;
  }

  /// Removes every sticky event of type [S] and its subtypes, and returns the
  /// latest one removed, or `null`.
  S? removeSticky<S extends Event>() {
    final latest = stickyEvent<S>();
    _sticky.removeWhere((_, event) => event is S);
    return latest;
  }

  /// Removes every sticky event.
  void clearSticky() => _sticky.clear();

  // ---------------------------------------------------------------------------
  // Interceptors
  // ---------------------------------------------------------------------------

  /// Adds an [interceptor] that runs on every emitted event, after the ones
  /// already added. Use it for logging, analytics, filtering, or mapping
  /// events.
  ///
  /// Exceptions thrown by an interceptor propagate to the caller of [emit].
  void addInterceptor(EventBoxInterceptor interceptor) {
    if (_isClosed) return;
    _interceptors = List.unmodifiable([..._interceptors, interceptor]);
  }

  /// Removes [interceptor]; returns whether it was registered.
  bool removeInterceptor(EventBoxInterceptor interceptor) {
    final index = _interceptors.indexOf(interceptor);
    if (index < 0) return false;
    _interceptors = List.unmodifiable([..._interceptors]..removeAt(index));
    return true;
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Destroys the box: cancels every [on] subscription, closes every stream,
  /// and clears sticky events and interceptors.
  ///
  /// Stream listeners receive a done event. Calling [destroy] more than once
  /// has no effect, and it is safe to call from inside a listener.
  void destroy() {
    if (_isClosed) return;
    _isClosed = true;

    final controllers = <StreamController<Event>>[
      for (final entry in _entries.values)
        if (entry.dispose() case final controller?) controller,
    ];
    _entries.clear();
    _dispatchCache.clear();
    _sticky.clear();
    _interceptors = const [];

    if (_dispatchDepth > 0) {
      _pendingClose = controllers;
    } else {
      _closeAll(controllers);
    }

    if (_log.isDebug) _log.debug('Destroyed');
  }

  static void _closeAll(List<StreamController<Event>> controllers) {
    for (var i = 0; i < controllers.length; i++) {
      controllers[i].close();
    }
  }

  /// Whether the box has been destroyed.
  bool get isClosed => _isClosed;
}
