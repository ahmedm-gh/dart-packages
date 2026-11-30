import 'package:event_box_flutter/event_box_flutter.dart';
import 'package:event_box_flutter_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('adding, viewing, and clearing the cart', (tester) async {
    final box = EventBox();
    addTearDown(box.destroy);
    final cart = Cart(box);
    addTearDown(cart.cancelEventBoxListeners);
    box.emit(const CartUpdated([]), sticky: true);

    await tester.pumpWidget(
      EventBoxProvider.value(value: box, child: const ShopApp()),
    );
    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Cart (0)'), findsOneWidget);

    await tester.tap(find.text('Add').first);
    await tester.pump();
    expect(find.text('Added Coffee'), findsOneWidget); // toast
    expect(find.text('In your cart: Coffee'), findsOneWidget);
    expect(find.text('Cart (1)'), findsOneWidget);

    await tester.tap(find.text('Cart (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(find.text('Nothing here yet'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Cart (0)'), findsOneWidget);
    expect(find.text('Your cart is empty'), findsOneWidget);

    // The toast hides itself after two seconds.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Added Coffee'), findsNothing);
  });
}
