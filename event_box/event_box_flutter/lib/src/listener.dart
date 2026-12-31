import 'dart:async';

import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'subscriber.dart';

/// Calls [onEvent] for every event of type [S] (and its subtypes), for side
/// effects such as navigation, dialogs, and snack bars. It never rebuilds.
///
/// The box comes from [box], or else from the closest `EventBoxProvider`.
/// The subscription is cancelled when the widget is removed from the tree.
///
/// Events that arrive while a frame is being built are delivered right after
/// that frame, so [onEvent] can always show UI.
class EventBoxListener<S extends Event> extends StatefulWidget {
  /// Creates a listener for events of type [S].
  const EventBoxListener({
    super.key,
    required this.onEvent,
    this.listenWhen,
    this.sticky = false,
    this.onError,
    this.box,
    this.child,
  });

  /// Called with each event that passes [listenWhen].
  final void Function(BuildContext context, S event) onEvent;

  /// Filters events before [onEvent]; return `false` to skip one.
  final bool Function(S event)? listenWhen;

  /// When `true`, the latest sticky event of type [S] (if any) is delivered
  /// to [onEvent] once the widget has been built.
  final bool sticky;

  /// Called when [onEvent] throws. See `EventBox.on`.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// The box to listen to. Defaults to the closest `EventBoxProvider`.
  final EventBox? box;

  /// The widget below this listener. Optional inside an
  /// [EventBoxMultiListener].
  final Widget? child;

  /// A copy of this listener with [child]; used by [EventBoxMultiListener].
  EventBoxListener<S> _withChild(Widget child) => EventBoxListener<S>(
        key: key,
        onEvent: onEvent,
        listenWhen: listenWhen,
        sticky: sticky,
        onError: onError,
        box: box,
        child: child,
      );

  @override
  State<EventBoxListener<S>> createState() => _EventBoxListenerState<S>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    addSubscriberProperties<S>(
      properties,
      sticky: sticky,
      onError: onError,
      box: box,
    );
    properties.add(ObjectFlagProperty<Function>.has('listenWhen', listenWhen));
  }
}

class _EventBoxListenerState<S extends Event>
    extends EventBoxSubscriberState<EventBoxListener<S>, S> {
  @override
  EventBox? get explicitBox => widget.box;

  @override
  bool get sticky => widget.sticky;

  @override
  void Function(Object error, StackTrace stackTrace)? get onError =>
      widget.onError;

  @override
  void didSubscribe(EventBox box, S? stickyEvent) {
    if (stickyEvent == null) return;
    // After the current build, so onEvent can use the built tree.
    scheduleMicrotask(() {
      if (mounted) handleEvent(stickyEvent);
    });
  }

  @override
  void handleEvent(S event) {
    if (widget.listenWhen?.call(event) == false) return;
    widget.onEvent(context, event);
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}

/// Merges several [EventBoxListener]s into one widget, to avoid nesting.
///
/// ```dart
/// EventBoxMultiListener(
///   listeners: [
///     EventBoxListener<LoggedOut>(onEvent: (context, _) => goToLogin(context)),
///     EventBoxListener<CartUpdated>(onEvent: (context, e) => showToast(e)),
///   ],
///   child: const HomePage(),
/// )
/// ```
class EventBoxMultiListener extends StatelessWidget {
  /// Creates a widget that applies every listener in [listeners] to [child].
  const EventBoxMultiListener({
    super.key,
    required this.listeners,
    required this.child,
  });

  /// The listeners to apply. Their own `child` is ignored.
  final List<EventBoxListener<Event>> listeners;

  /// The widget below the listeners.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    var result = child;
    for (var i = listeners.length - 1; i >= 0; i--) {
      result = listeners[i]._withChild(result);
    }
    return result;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('listeners', listeners.length));
  }
}
