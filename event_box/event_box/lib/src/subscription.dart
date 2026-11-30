part of 'event_box.dart';

/// A handler registered with [EventBox.on] or [EventBoxObserver.onEventBox].
abstract interface class EventBoxSubscription {
  /// Whether the handler still receives events: `false` after [cancel] or
  /// after the box is destroyed.
  bool get isActive;

  /// Stops delivering events to the handler. Safe to call more than once,
  /// and from inside a handler.
  void cancel();
}

final class _HandlerSubscription<S extends Event>
    implements EventBoxSubscription {
  final _TypeEntry<S> _entry;
  final void Function(S event) _onData;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  bool _active = true;

  /// Called once by [cancel]; used by [EventBoxObserver] to forget the
  /// subscription.
  void Function()? _onCancel;

  /// Called once when the box is destroyed; used by sticky streams to close.
  void Function()? _onClose;

  _HandlerSubscription(this._entry, this._onData, this._onError);

  @override
  bool get isActive => _active;

  @override
  void cancel() {
    if (!_active) return;
    _active = false;
    _onClose = null;
    _entry.remove(this);
    final onCancel = _onCancel;
    _onCancel = null;
    onCancel?.call();
  }

  void _close() {
    _active = false;
    final onClose = _onClose;
    _onClose = null;
    onClose?.call();
  }
}

final class _ClosedSubscription implements EventBoxSubscription {
  const _ClosedSubscription();

  @override
  bool get isActive => false;

  @override
  void cancel() {}
}
