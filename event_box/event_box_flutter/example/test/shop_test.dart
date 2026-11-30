import 'package:event_box_flutter/event_box_flutter.dart';
import 'package:event_box_flutter_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

    await tester.tap(find.widgetWithText(FilledButton, 'Add').first);
    await tester.pump();
    expect(find.text('Added Coffee'), findsOneWidget);
    expect(find.text('In your cart: Coffee'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // badge

    await tester.tap(find.byIcon(Icons.shopping_cart));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Coffee'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.text('Nothing here yet'), findsOneWidget);
  });
}
