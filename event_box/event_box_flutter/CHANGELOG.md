## 1.0.1

- Reformatted package files with `dart format` matching the declared `environment.sdk` lower bound (`>=3.0.0`) to restore `160/160` pub points.
- No functional or API changes.

## 1.0.0

- Initial release.
- `EventBoxProvider` (owning, with `create`) and `EventBoxProvider.value` (external box), with `EventBoxProvider.of` / `maybeOf` and a helpful error when no provider is found.
- `EventBoxListener` for side effects, with `listenWhen` and `sticky`, and `EventBoxMultiListener` to avoid nesting.
- `EventBoxBuilder` that rebuilds with the latest event, with `initialEvent`, `sticky`, `buildWhen`, and `child`.
- `EventBoxSelector` that rebuilds only when a value selected from the latest event changes.
- `EventBoxStateMixin` for `State` classes: `onEventBox`, `emitToEventBox`, and automatic cancellation in `dispose`.
- `EventValueNotifier` (and `box.notifier<S>()`), a `ValueListenable` of the latest event.
- `context.eventBox` and `context.emitEvent` extensions.
- `EventBoxFlutterLoggers.debugPrint` logger for the `flutter run` console.
- Events emitted while a frame is being built are delivered right after that frame, so listeners can always call `setState` or show UI.
- Every widget accepts an explicit `box`, so a provider is optional.
- Every widget reports its settings (and builders/selectors their current event or value) to the DevTools widget inspector through `debugFillProperties`.
- Built on `package:flutter/widgets.dart` only, with no Material or Cupertino dependency; supports Dart 3.0+ and Flutter 3.10+.
- Re-exports `package:event_box/event_box.dart`.
