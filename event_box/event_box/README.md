# event_box

[![pub package](https://img.shields.io/pub/v/event_box.svg)](https://pub.dev/packages/event_box)
[![Star on GitHub](https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github)](https://github.com/ahmedm-gh/dart-packages)
[![GitHub](https://img.shields.io/badge/GitHub-ahmedm--gh-blue?logo=github)](https://github.com/ahmedm-gh)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-pink?logo=github)](https://github.com/sponsors/ahmedm-gh)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg)](https://opensource.org/licenses/MIT)

A zero-dependency, type-safe event bus for Dart and Flutter: emit events from anywhere and listen to them by type, including supertypes, with cached synchronous dispatch, sticky events, interceptors, and automatic subscription cleanup.

---

## Features

- **Type-Based Routing**: `on<S>()` and `events<S>()` deliver `S` events already typed. No casts and no `where` filters.
- **Polymorphic Listening**: Listening to a supertype also receives all of its subtypes, which works well with `sealed` event hierarchies. `on<Event>()` receives everything.
- **Two Ways to Listen**: `on<S>(handler)` calls your function directly and is about twice as fast as a stream. `events<S>()` gives you a broadcast `Stream` for `await for`, stream operators, and `StreamBuilder`.
- **Cached Dispatch**: The listeners that match a concrete event type are resolved once and cached, so later emits cost a single `O(1)` map lookup.
- **Synchronous by Default**: Events reach listeners immediately. Use `EventBox(sync: false)` to deliver each emit in a microtask.
- **Sticky Events**: `emit(event, sticky: true)` keeps the latest event of each type for listeners that subscribe later.
- **Interceptors**: Observe, replace, or drop any event before it is delivered.
- **Isolated Listener Errors**: A throwing handler never stops the others. The error goes to your `onError`, or is logged and forwarded to the zone.
- **Leak-Safe Observers**: The `EventBoxObserver` mixin tracks subscriptions, cancels them all in one call, and catches duplicate handlers in debug mode.
- **Safe Teardown**: `destroy()` cancels every handler and closes every stream, even when called from inside a listener.
- **Pluggable Logging**: Choose a log level and send records to `dart:developer`, the console, or your own logger, for every box or per box.
- **Sealed, Mappable Errors**: Every error is a subclass of the sealed `EventBoxError`, and an error mapper converts them into your app's own error type.
- **Zero Dependencies**: Pure Dart with no third-party runtime dependencies. Works on every platform, including Web and WASM.

---

> **Using Flutter?** [`event_box_flutter`](https://pub.dev/packages/event_box_flutter) adds a provider, listeners, builders, selectors, and a `State` mixin on top of this package.

---

## Getting Started

### Installation

Add `event_box` to your `pubspec.yaml`:

```yaml
dependencies:
  event_box: ^1.0.0
```

Or run:

```bash
dart pub add event_box
# or for Flutter
flutter pub add event_box
```

### Import

```dart
import 'package:event_box/event_box.dart';
```

---

## Usage

### 1. Basic Usage

Define events by extending `Event`, then emit and listen:

```dart
import 'package:event_box/event_box.dart';

class CartUpdated extends Event {
  final int items;
  const CartUpdated(this.items);
}

void main() {
  final box = EventBox();

  final sub = box.on<CartUpdated>((e) {
    print('Cart now has ${e.items} items');
  });

  box.emit(const CartUpdated(3)); // Cart now has 3 items

  sub.cancel();
  box.destroy();
}
```

### 2. Handlers or Streams

`on<S>()` is the fastest way to listen. Use `events<S>()` when you want a `Stream`:

```dart
// Direct handler: returns an EventBoxSubscription.
final sub = box.on<CartUpdated>((e) => render(e.items));

// Stream: works with await for, map, where, StreamBuilder, and so on.
final next = await box.events<CartUpdated>().first;
```

For each event, listeners run in registration order. Within one type, handlers run before stream listeners.

### 3. Listening to Event Hierarchies

A listener for a supertype receives every subtype. With a `sealed` base class, `switch` is checked for exhaustiveness:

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

box.on<AuthEvent>(
  (e) => switch (e) {
    LoggedIn(:final user) => print('Welcome, $user'),
    LoggedOut() => print('Goodbye'),
  },
);

// Every event on the box, e.g. for analytics or debugging.
box.on<Event>((e) => print('[all] $e'));
```

### 4. Sticky Events

A sticky event is kept as the latest event of its runtime type. Listeners that pass `sticky: true` receive the latest matching one as soon as they subscribe:

```dart
box.emit(const LoggedIn('ahmed'), sticky: true);

// Later, e.g. when a new screen opens:
box.on<AuthEvent>((e) => print('Current: $e'), sticky: true); // Current: LoggedIn

box.stickyEvent<AuthEvent>();  // the latest AuthEvent, or null
box.removeSticky<AuthEvent>(); // forget every sticky AuthEvent
box.clearSticky();             // forget everything
```

`on(sticky: true)` delivers the sticky event right away. `events(sticky: true)` replays it to each new listener, asynchronously.

### 5. Interceptors

Interceptors see every event before it is delivered. Return the event to pass it on, another event to replace it, or `null` to drop it:

```dart
final box = EventBox(
  interceptors: [
    (e) {
      analytics.track(e.logMessage);
      return e;
    },
    (e) => e is CartUpdated && e.items < 0 ? null : e,
  ],
);

box.addInterceptor(myInterceptor);
box.removeInterceptor(myInterceptor);
```

### 6. Observers with Automatic Cleanup

Mix `EventBoxObserver` into any class that listens to the box. Every handler registered with `onEventBox` is cancelled by one call to `cancelEventBoxListeners()`:

```dart
class CartController with EventBoxObserver {
  @override
  final EventBox eventBox;

  int items = 0;

  CartController(this.eventBox) {
    onEventBox<CartUpdated>((e) => items = e.items);
    onEventBox<LoggedOut>((_) => emitToEventBox(const CartUpdated(0)));
  }

  void dispose() => cancelEventBoxListeners();
}
```

- `onEventBox` returns the subscription, so you can also cancel a single handler. It accepts `onError` and `sticky`, like `on`.
- Registering a second handler for the same type throws an `EventBoxDuplicateHandlerError` in debug mode.
- As a last resort, a finalizer cancels the subscriptions of an observer that is garbage collected without cancelling them. The finalizer cannot run while a live box still holds a handler that references the observer, which is the usual case, so always call `cancelEventBoxListeners()`.

### 7. Listener Errors

A handler that throws never stops the other listeners. Pass `onError` to handle the error yourself:

```dart
box.on<CartUpdated>(
  (e) => save(e),
  onError: (error, stackTrace) => showSnackBar('Could not save the cart'),
);
```

Without `onError`, the error is logged as an `EventBoxListenerError` and forwarded to the current zone's uncaught error handler, the same as an error in a stream listener. In Flutter that is `PlatformDispatcher.onError`, so your crash reporting still sees it.

### 8. Logging

By default every box reports warnings and errors to `dart:developer` and keeps routine operations quiet. You can change the level, the logger, or both, for every box:

```dart
EventBox.globalLogLevel = EventBoxLogLevel.debug; // trace every emit and subscription
EventBox.globalLogLevel = EventBoxLogLevel.off;   // silence logging

EventBox.globalLogger = EventBoxLoggers.console;   // print to stdout
EventBox.globalLogger = EventBoxLoggers.silent;    // discard everything
EventBox.globalLogger = EventBoxLoggers.developer; // the default

// Or any function that takes an EventBoxLogRecord:
EventBox.globalLogger = (record) => myLogger.log(
  record.level.value,
  '[${record.tag}] ${record.message}',
  record.error,
  record.stackTrace,
);
```

You can also override them for a single box. Anything you leave out falls back to the global setting:

```dart
final box = EventBox(
  logLevel: EventBoxLogLevel.debug,
  logger: EventBoxLoggers.console,
);
```

`Event.logMessage` controls how an event appears in logs. Override it to include fields:

```dart
class CartUpdated extends Event {
  final int items;
  const CartUpdated(this.items);

  @override
  String get logMessage => 'CartUpdated($items)';
}
```

### 9. Errors and Error Mapping

Every error the box reports is a subclass of the sealed `EventBoxError`:

| Error | When |
| --- | --- |
| `EventBoxClosedError` | `emit`, `on` or `events` was called on a destroyed box. It is logged, and the call does nothing. |
| `EventBoxListenerError` | A handler threw and had no `onError`. It is logged, and the original error goes to the zone. |
| `EventBoxDuplicateHandlerError` | `onEventBox<S>` was called twice for the same `S` on one observer. It is thrown in debug mode. |
| `EventBoxLeakedSubscriptionsError` | An observer was garbage collected without `cancelEventBoxListeners()`. It is logged as a warning. |

An error mapper converts them into your app's own error type before they are logged or thrown. Because the class is sealed, the `switch` must handle every case:

```dart
EventBox.globalErrorMapper = (error) => switch (error) {
  EventBoxClosedError(:final operation) =>
    AppFailure('Event box destroyed during ${operation.name}'),
  EventBoxListenerError(:final cause) => AppFailure('Listener failed: $cause'),
  EventBoxDuplicateHandlerError(:final eventType) =>
    AppFailure('Duplicate handler for $eventType'),
  EventBoxLeakedSubscriptionsError() => null, // keep the default error
};

EventBox.globalErrorMapper = null;           // back to the default errors
final box = EventBox(errorMapper: myMapper); // or for one box
```

### 10. Sharing a Box

`event_box` does not hold a global instance. Create one box and share it however your app shares services, for example with [`dependency_box`](https://pub.dev/packages/dependency_box):

```dart
dbox.addLazySingleton<EventBox>((_) => EventBox());

dbox.get<EventBox>().emit(const LoggedOut());
```

---

## Supporting & Contributing

If you find `event_box` helpful, here are several ways you can support the project:

### 🌟 Community Support

- **Star the Repository**: Star [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages) on GitHub to help others discover it.
- **Report Issues & Ideas**: Found a bug or need an improvement? Open an issue on [GitHub Issues](https://github.com/ahmedm-gh/dart-packages/issues).
- **Contribute**: Pull requests for optimizations, documentation, or examples are always welcome.
- **Spread the Word**: Recommend `event_box` in your Flutter/Dart teams, blogs, or communities.

### ☕ Sponsorship & Backing

- **Sponsor on GitHub**: If this package brings value to your commercial apps, consider supporting its maintenance via [GitHub Sponsors](https://github.com/sponsors/ahmedm-gh).
- **Buy Me a Coffee**: Support development with a one-time coffee or recurring donation via [Buy Me a Coffee](https://buymeacoffee.com/ahmeds1).

## Author & Maintainer

Created and maintained by **[AHMED M.](https://github.com/ahmedm-gh)**  

- GitHub: [@ahmedm-gh](https://github.com/ahmedm-gh)
- Repository: [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages)

## License

This package is licensed under the [MIT License](./LICENSE).
