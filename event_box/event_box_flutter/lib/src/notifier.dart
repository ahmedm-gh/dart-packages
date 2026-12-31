import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart';

import 'safe_run.dart';

/// A [ValueListenable] holding the latest event of type [S] (or a subtype),
/// for use with `ValueListenableBuilder`, `ListenableBuilder`,
/// `AnimatedBuilder`, or `Listenable.merge`.
///
/// Call [dispose] when done, which cancels the subscription.
class EventValueNotifier<S extends Event> extends ChangeNotifier
    implements ValueListenable<S?> {
  /// Creates a notifier for events of type [S] on [box].
  ///
  /// Starts from [initialValue], or else from the latest sticky event when
  /// [sticky] is `true`.
  EventValueNotifier(EventBox box, {bool sticky = false, S? initialValue})
      : _value = initialValue ?? (sticky ? box.stickyEvent<S>() : null) {
    _sub = box.on<S>(_onEvent);
  }

  late final EventBoxSubscription _sub;
  S? _value;
  bool _disposed = false;

  @override
  S? get value => _value;

  bool _isAlive() => !_disposed;

  void _onEvent(S event) {
    _value = event;
    // Listeners usually call setState, which is not allowed mid-frame.
    runWhenSafe(_isAlive, notifyListeners);
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}

/// Flutter helpers on [EventBox].
extension EventBoxFlutterExtension on EventBox {
  /// Creates an [EventValueNotifier] for events of type [S] on this box.
  EventValueNotifier<S> notifier<S extends Event>({
    bool sticky = false,
    S? initialValue,
  }) =>
      EventValueNotifier<S>(this, sticky: sticky, initialValue: initialValue);
}
