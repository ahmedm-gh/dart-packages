import 'package:event_box/event_box.dart';
import 'package:flutter/widgets.dart';

import 'provider.dart';

/// Shortcuts to the closest `EventBoxProvider`.
extension EventBoxContext on BuildContext {
  /// The [EventBox] from the closest `EventBoxProvider`, without subscribing
  /// this context to changes. Safe in callbacks and `initState`.
  EventBox get eventBox => EventBoxProvider.of(this, listen: false);

  /// Emits [event] on the closest provider's [EventBox].
  void emitEvent(Event event, {bool sticky = false}) =>
      eventBox.emit(event, sticky: sticky);
}
