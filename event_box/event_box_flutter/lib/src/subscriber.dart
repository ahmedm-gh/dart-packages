import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'provider.dart';
import 'safe_run.dart';

/// Adds the diagnostics shared by every subscribing widget, shown in the
/// DevTools widget inspector.
void addSubscriberProperties<S extends Event>(
  DiagnosticPropertiesBuilder properties, {
  required bool sticky,
  required Function? onError,
  required EventBox? box,
}) {
  properties
    ..add(DiagnosticsProperty<Type>('eventType', S))
    ..add(FlagProperty('sticky', value: sticky, ifTrue: 'sticky'))
    ..add(ObjectFlagProperty<Function>.has('onError', onError))
    ..add(DiagnosticsProperty<EventBox>('box', box, defaultValue: null));
}

/// Shared base of the widgets that subscribe to one event type [S].
///
/// Resolves the box (the widget's own, or the closest [EventBoxProvider]),
/// re-subscribes when it changes, and defers events that arrive mid-frame.
abstract class EventBoxSubscriberState<
  W extends StatefulWidget,
  S extends Event
>
    extends State<W> {
  /// The box passed to the widget, if any.
  EventBox? get explicitBox;

  /// Whether to start from the latest sticky event of type [S].
  bool get sticky;

  /// The widget's `onError` callback, read when subscribing.
  void Function(Object error, StackTrace stackTrace)? get onError;

  /// Called when (re)subscribing to [box], before the next build.
  /// [stickyEvent] is the latest sticky event when [sticky] is `true`.
  void didSubscribe(EventBox box, S? stickyEvent);

  /// Called with each event, never mid-frame and never after dispose.
  void handleEvent(S event);

  EventBox? _box;
  EventBoxSubscription? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve();
  }

  void _resolve() {
    final box = explicitBox ?? EventBoxProvider.of(context);
    if (identical(box, _box)) return;

    _sub?.cancel();
    _box = box;
    _sub = box.on<S>(_onEvent, onError: onError);
    didSubscribe(box, sticky ? box.stickyEvent<S>() : null);
  }

  bool _isAlive() => mounted;

  void _onEvent(S event) {
    if (!mounted) return;
    runWhenSafe(_isAlive, () => handleEvent(event));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    super.dispose();
  }
}
