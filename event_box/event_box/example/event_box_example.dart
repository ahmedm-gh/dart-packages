import 'package:event_box/event_box.dart';

/// Base type for authentication events.
sealed class AuthEvent extends Event {
  const AuthEvent();
}

class LoggedIn extends AuthEvent {
  final String user;
  const LoggedIn(this.user);

  @override
  String get logMessage => 'LoggedIn($user)';
}

class LoggedOut extends AuthEvent {
  const LoggedOut();
}

class CartUpdated extends Event {
  final int items;
  const CartUpdated(this.items);
}

/// A controller that tracks its own subscriptions via [EventBoxObserver].
class CartController with EventBoxObserver {
  @override
  final EventBox eventBox;

  int items = 0;

  CartController(this.eventBox) {
    onEventBox<LoggedOut>((_) => emitToEventBox(const CartUpdated(0)));
    onEventBox<CartUpdated>((event) => items = event.items);
  }

  void dispose() => cancelEventBoxListeners();
}

void main() {
  final box = EventBox(
    // Drop negative cart updates before anyone sees them.
    interceptors: [(e) => e is CartUpdated && e.items < 0 ? null : e],
  );

  // 1. Listen to a single type with a direct handler (fastest).
  final cartSub = box.on<CartUpdated>((e) => print('Cart now has ${e.items}'));

  // 2. Listen to a supertype: receives every AuthEvent subtype.
  box.on<AuthEvent>(
    (e) => switch (e) {
      LoggedIn(:final user) => print('Welcome, $user'),
      LoggedOut() => print('Goodbye'),
    },
  );

  // 3. Listen to everything as a Stream.
  box.events<Event>().listen((e) => print('[all] $e'));

  final cart = CartController(box);

  box.emit(const LoggedIn('ahmed'), sticky: true);
  box.emit(const CartUpdated(3));
  box.emit(const CartUpdated(-1)); // dropped by the interceptor

  // 4. Late subscribers can still get the latest sticky event.
  box.on<AuthEvent>((e) => print('Late subscriber saw $e'), sticky: true);

  box.emit(const LoggedOut());
  print('Controller sees ${cart.items} items');

  cartSub.cancel();
  cart.dispose();
  box.destroy();
}
