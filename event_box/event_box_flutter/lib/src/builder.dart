import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'subscriber.dart';

/// Rebuilds with the latest event of type [S] (or a subtype).
///
/// [builder] receives `null` until the first event arrives, unless an
/// [initialEvent] is given or [sticky] finds a sticky event. Use [buildWhen]
/// to skip rebuilds, and [child] for a subtree that does not depend on the
/// event.
///
/// The box comes from [box], or else from the closest `EventBoxProvider`.
class EventBoxBuilder<S extends Event> extends StatefulWidget {
  /// Creates a widget that rebuilds on events of type [S].
  const EventBoxBuilder({
    super.key,
    required this.builder,
    this.initialEvent,
    this.sticky = false,
    this.buildWhen,
    this.onError,
    this.box,
    this.child,
  });

  /// Builds the widget for the latest event, or `null` before the first one.
  final Widget Function(BuildContext context, S? event, Widget? child) builder;

  /// The event to build with before any event arrives. Takes precedence over
  /// [sticky].
  final S? initialEvent;

  /// When `true`, the first build uses the latest sticky event of type [S].
  final bool sticky;

  /// Decides whether [current] should trigger a rebuild; [previous] is the
  /// last event received (or the initial one).
  final bool Function(S? previous, S current)? buildWhen;

  /// Called when an event handler throws. See `EventBox.on`.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// The box to listen to. Defaults to the closest `EventBoxProvider`.
  final EventBox? box;

  /// A widget passed to [builder] unchanged, to avoid rebuilding it.
  final Widget? child;

  @override
  State<EventBoxBuilder<S>> createState() => _EventBoxBuilderState<S>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    addSubscriberProperties<S>(
      properties,
      sticky: sticky,
      onError: onError,
      box: box,
    );
    properties
      ..add(
        DiagnosticsProperty<S>(
          'initialEvent',
          initialEvent,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<Function>.has('buildWhen', buildWhen));
  }
}

class _EventBoxBuilderState<S extends Event>
    extends EventBoxSubscriberState<EventBoxBuilder<S>, S> {
  S? _event;

  @override
  EventBox? get explicitBox => widget.box;

  @override
  bool get sticky => widget.sticky;

  @override
  void Function(Object error, StackTrace stackTrace)? get onError =>
      widget.onError;

  @override
  void didSubscribe(EventBox box, S? stickyEvent) {
    _event = widget.initialEvent ?? stickyEvent;
  }

  @override
  void handleEvent(S event) {
    final previous = _event;
    _event = event;
    if (widget.buildWhen?.call(previous, event) ?? true) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _event, widget.child);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<S>('event', _event, defaultValue: null));
  }
}

/// Rebuilds only when the value selected from the latest event of type [S]
/// changes (compared with `==`).
///
/// ```dart
/// EventBoxSelector<CartUpdated, bool>(
///   selector: (e) => e.items > 0,
///   initialValue: false,
///   builder: (context, hasItems, _) => CartBadge(visible: hasItems),
/// )
/// ```
class EventBoxSelector<S extends Event, T> extends StatefulWidget {
  /// Creates a widget that rebuilds when [selector]'s result changes.
  const EventBoxSelector({
    super.key,
    required this.selector,
    required this.initialValue,
    required this.builder,
    this.sticky = false,
    this.onError,
    this.box,
    this.child,
  });

  /// Selects the value to build with from an event.
  final T Function(S event) selector;

  /// The value before any event arrives (and when [sticky] finds none).
  final T initialValue;

  /// Builds the widget for the selected value.
  final Widget Function(BuildContext context, T value, Widget? child) builder;

  /// When `true`, the first build selects from the latest sticky event of
  /// type [S].
  final bool sticky;

  /// Called when [selector] throws. See `EventBox.on`.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// The box to listen to. Defaults to the closest `EventBoxProvider`.
  final EventBox? box;

  /// A widget passed to [builder] unchanged, to avoid rebuilding it.
  final Widget? child;

  @override
  State<EventBoxSelector<S, T>> createState() => _EventBoxSelectorState<S, T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    addSubscriberProperties<S>(
      properties,
      sticky: sticky,
      onError: onError,
      box: box,
    );
    properties.add(DiagnosticsProperty<T>('initialValue', initialValue));
  }
}

class _EventBoxSelectorState<S extends Event, T>
    extends EventBoxSubscriberState<EventBoxSelector<S, T>, S> {
  late T _value;

  @override
  EventBox? get explicitBox => widget.box;

  @override
  bool get sticky => widget.sticky;

  @override
  void Function(Object error, StackTrace stackTrace)? get onError =>
      widget.onError;

  @override
  void didSubscribe(EventBox box, S? stickyEvent) {
    _value = stickyEvent == null
        ? widget.initialValue
        : widget.selector(stickyEvent);
  }

  @override
  void handleEvent(S event) {
    final next = widget.selector(event);
    if (next != _value) setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _value, widget.child);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<T>('value', _value));
  }
}
