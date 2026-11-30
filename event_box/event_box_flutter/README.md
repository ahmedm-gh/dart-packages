# event_box_flutter

[![pub package](https://img.shields.io/pub/v/event_box_flutter.svg)](https://pub.dev/packages/event_box_flutter)
[![Star on GitHub](https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github)](https://github.com/ahmedm-gh/dart-packages)
[![GitHub](https://img.shields.io/badge/GitHub-ahmedm--gh-blue?logo=github)](https://github.com/ahmedm-gh)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-pink?logo=github)](https://github.com/sponsors/ahmedm-gh)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg)](https://opensource.org/licenses/MIT)

Flutter widgets for [`event_box`](https://pub.dev/packages/event_box). Provide an `EventBox` to the widget tree, then react to typed events with listeners, builders, selectors, and a `State` mixin. Subscriptions are cancelled for you, and it is safe to emit events from anywhere, including during a build.

---

## Features

- **EventBoxProvider**: Provides an `EventBox` to a subtree. It can create and own the box, or take one you manage.
- **EventBoxListener**: Runs side effects such as navigation, dialogs, and snack bars for each event, without rebuilding. `EventBoxMultiListener` combines several listeners without nesting.
- **EventBoxBuilder**: Rebuilds with the latest event, with `buildWhen` to skip rebuilds.
- **EventBoxSelector**: Rebuilds only when a value derived from the latest event changes.
- **EventBoxStateMixin**: Adds `onEventBox` to any `State`. Its handlers are cancelled in `dispose`.
- **EventValueNotifier**: A `ValueListenable` of the latest event, for `ValueListenableBuilder`, `ListenableBuilder`, and `AnimatedBuilder`.
- **Sticky Support**: Every widget can start from the latest sticky event, so screens opened later show the current state immediately.
- **Frame-Safe Delivery**: `event_box` delivers events synchronously. When an event arrives while a frame is being built, these widgets deliver it right after the frame, so `setState` and showing UI always work.
- **Polymorphic**: Listening to a supertype receives all of its subtypes, which pairs well with `sealed` event classes and `switch`.
- **Provider Optional**: Every widget accepts an explicit `box`, so you can use a box from `dependency_box` or anywhere else.
- **DevTools Friendly**: Every widget shows its event type and settings in the Widget Inspector, and builders and selectors also show their current event or value.
- **Widgets Layer Only**: Built on `package:flutter/widgets.dart`, with no Material or Cupertino dependency, so it works with any design system. The example app is built with plain widgets too.

---

## Getting Started

### Requirements

Dart 3.0+ and Flutter 3.10+. The package only depends on `event_box` and Flutter's widgets layer.

### Installation

```yaml
dependencies:
  event_box_flutter: ^1.0.0
```

Or run:

```bash
flutter pub add event_box_flutter
```

### Import

```dart
import 'package:event_box_flutter/event_box_flutter.dart';
```

This also exports everything from `package:event_box/event_box.dart`.

---

## Usage

### 1. Provide a Box

```dart
void main() {
  runApp(
    EventBoxProvider(
      create: () => EventBox(), // destroyed when the provider is disposed
      child: const MyApp(),
    ),
  );
}

// Or provide a box you manage yourself (it is never destroyed by the provider):
EventBoxProvider.value(value: myBox, child: const MyApp());
```

Read it anywhere below:

```dart
context.eventBox.emit(const CartUpdated(3));
context.emitEvent(const CartUpdated(3)); // shortcut
EventBoxProvider.of(context);            // rebuilds this context if the box is replaced
```

### 2. React with Side Effects: `EventBoxListener`

```dart
EventBoxListener<ItemAdded>(
  listenWhen: (e) => e.showToast,
  onEvent: (context, e) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('Added ${e.name}'))),
  child: const ProductList(),
)
```

Combine several listeners without nesting:

```dart
EventBoxMultiListener(
  listeners: [
    EventBoxListener<LoggedOut>(onEvent: (context, _) => goToLogin(context)),
    EventBoxListener<PaymentFailed>(onEvent: (context, e) => showError(context, e)),
  ],
  child: const HomePage(),
)
```

### 3. Rebuild with the Latest Event: `EventBoxBuilder`

```dart
EventBoxBuilder<CartUpdated>(
  sticky: true, // start from the latest sticky CartUpdated
  buildWhen: (previous, current) => previous?.items != current.items,
  builder: (context, event, child) => Text('Items: ${event?.items ?? 0}'),
)
```

`event` is `null` until the first event, unless you pass `initialEvent` or `sticky` finds one.

### 4. Rebuild Only When Something Changes: `EventBoxSelector`

```dart
EventBoxSelector<CartUpdated, bool>(
  selector: (e) => e.items > 0,
  initialValue: false,
  builder: (context, hasItems, child) => CartBadge(visible: hasItems),
)
```

The badge rebuilds when the cart becomes empty or non-empty, not on every update.

### 5. Listen from a `State`: `EventBoxStateMixin`

```dart
class _CartPageState extends State<CartPage> with EventBoxStateMixin {
  List<String> items = const [];

  @override
  void initState() {
    super.initState();
    onEventBox<CartUpdated>(
      (e) => setState(() => items = e.items),
      sticky: true,
    );
  }

  void clear() => emitToEventBox(const CartCleared());

  // No dispose needed: handlers are cancelled automatically.
}
```

To use a box that is not provided by an `EventBoxProvider`, override `eventBox`:

```dart
@override
EventBox get eventBox => dbox.get<EventBox>();
```

### 6. Listenables: `EventValueNotifier`

```dart
final cart = box.notifier<CartUpdated>(sticky: true);

ValueListenableBuilder<CartUpdated?>(
  valueListenable: cart,
  builder: (context, event, _) => Text('${event?.items ?? 0}'),
);

cart.dispose(); // cancels the subscription
```

### 7. Event Hierarchies

Listening to a supertype receives all of its subtypes:

```dart
sealed class AuthEvent extends Event {
  const AuthEvent();
}

class LoggedIn extends AuthEvent {
  final String user;
  const LoggedIn(this.user);
}

class LoggedOut extends AuthEvent {
  const LoggedOut();
}

EventBoxBuilder<AuthEvent>(
  sticky: true,
  builder: (context, event, _) => switch (event) {
    LoggedIn(:final user) => Text('Hi, $user'),
    LoggedOut() || null => const Text('Please sign in'),
  },
)
```

### 8. Logging in Flutter

`dart:developer` logs (the `event_box` default) appear in DevTools and the IDE debug console, but not in the `flutter run` terminal. To see them there, use `debugPrint`:

```dart
EventBox.globalLogLevel = EventBoxLogLevel.debug;
EventBox.globalLogger = EventBoxFlutterLoggers.debugPrint;
```

### Delivery Timing

- Outside a frame, for example in a tap handler or after an `await`, events reach listeners synchronously, inside `emit`.
- During a frame, for example when emitted from a `build` method, events are delivered right after that frame. An `onError` callback only catches errors from synchronous deliveries. Errors from deferred deliveries are reported by Flutter.
- Sticky events in `EventBoxListener` and `EventBoxStateMixin` are delivered once the widget is built and `initState` has returned.

---

## Supporting & Contributing

If you find `event_box_flutter` helpful, here are several ways you can support the project:

### 🌟 Community Support

- **Star the Repository**: Star [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages) on GitHub to help others discover it.
- **Report Issues & Ideas**: Found a bug or need an improvement? Open an issue on [GitHub Issues](https://github.com/ahmedm-gh/dart-packages/issues).
- **Contribute**: Pull requests for optimizations, documentation, or examples are always welcome.
- **Spread the Word**: Recommend `event_box_flutter` in your Flutter/Dart teams, blogs, or communities.

### ☕ Sponsorship & Backing

- **Sponsor on GitHub**: If this package brings value to your commercial apps, consider supporting its maintenance via [GitHub Sponsors](https://github.com/sponsors/ahmedm-gh).
- **Buy Me a Coffee**: Support development with a one-time coffee or recurring donation via [Buy Me a Coffee](https://buymeacoffee.com/ahmeds1).

## Author & Maintainer

Created and maintained by **[AHMED M.](https://github.com/ahmedm-gh)**  

- GitHub: [@ahmedm-gh](https://github.com/ahmedm-gh)
- Repository: [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages)

## License

This package is licensed under the [MIT License](./LICENSE).
