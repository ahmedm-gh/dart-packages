import 'dart:async';

import 'package:event_box/event_box.dart';
import 'package:flutter/widgets.dart';

import 'provider.dart';
import 'safe_run.dart';

/// Lets a [State] listen to an [EventBox] with handlers that are cancelled
/// automatically in [dispose].
///
/// ```dart
/// class _CartPageState extends State<CartPage> with EventBoxStateMixin {
///   int items = 0;
///
///   @override
///   void initState() {
///     super.initState();
///     onEventBox<CartUpdated>((e) => setState(() => items = e.items));
///   }
/// }
/// ```
///
/// Handlers run immediately, except while a frame is being built, when they
/// run right after it, so they can always call `setState`. Sticky events are
/// delivered after `initState` returns.
mixin EventBoxStateMixin<T extends StatefulWidget> on State<T> {
  final List<EventBoxSubscription> _subs = [];
  EventBox? _box;

  /// The box this state listens to: the closest `EventBoxProvider`, looked up
  /// once. Override it to use a box from elsewhere.
  EventBox get eventBox => _box ??= EventBoxProvider.of(context, listen: false);

  bool _isAlive() => mounted;

  /// Calls [onData] with every event of type [S] (and its subtypes) until
  /// this state is disposed. See `EventBox.on` for [onError] and [sticky].
  EventBoxSubscription onEventBox<S extends Event>(
    void Function(S event) onData, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool sticky = false,
  }) {
    final box = eventBox;
    final sub = box.on<S>((event) {
      if (mounted) runWhenSafe(_isAlive, () => onData(event));
    }, onError: onError);
    _subs.add(sub);

    if (sticky) {
      final last = box.stickyEvent<S>();
      if (last != null) {
        scheduleMicrotask(() {
          if (mounted && sub.isActive) onData(last);
        });
      }
    }
    return sub;
  }

  /// Emits [event] on [eventBox].
  void emitToEventBox(Event event, {bool sticky = false}) =>
      eventBox.emit(event, sticky: sticky);

  /// Cancels every handler registered with [onEventBox]. Called by
  /// [dispose].
  void cancelEventBoxListeners() {
    for (var i = 0; i < _subs.length; i++) {
      _subs[i].cancel();
    }
    _subs.clear();
  }

  @override
  void dispose() {
    cancelEventBoxListeners();
    super.dispose();
  }
}
