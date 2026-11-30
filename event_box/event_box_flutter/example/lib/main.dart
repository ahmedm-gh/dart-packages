import 'package:event_box_flutter/event_box_flutter.dart';
import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// Events
// -----------------------------------------------------------------------------

class ItemAdded extends Event {
  final String name;
  const ItemAdded(this.name);

  @override
  String get logMessage => 'ItemAdded($name)';
}

class CartCleared extends Event {
  const CartCleared();
}

/// Emitted as a sticky event, so late subscribers see the current cart.
class CartUpdated extends Event {
  final List<String> items;
  const CartUpdated(this.items);

  @override
  String get logMessage => 'CartUpdated(${items.length} items)';
}

// -----------------------------------------------------------------------------
// Logic: plain Dart, no widgets.
// -----------------------------------------------------------------------------

class Cart with EventBoxObserver {
  Cart(this.eventBox) {
    onEventBox<ItemAdded>((e) => _publish([..._items, e.name]));
    onEventBox<CartCleared>((_) => _publish(const []));
  }

  @override
  final EventBox eventBox;

  List<String> _items = const [];

  void _publish(List<String> items) {
    _items = items;
    emitToEventBox(CartUpdated(items), sticky: true);
  }
}

// -----------------------------------------------------------------------------
// UI
// -----------------------------------------------------------------------------

void main() {
  EventBox.globalLogLevel = EventBoxLogLevel.debug;
  EventBox.globalLogger = EventBoxFlutterLoggers.debugPrint;

  runApp(
    EventBoxProvider(
      create: () {
        final box = EventBox();
        Cart(box); // Lives as long as the box: its handlers are held by it.
        box.emit(const CartUpdated([]), sticky: true);
        return box;
      },
      child: const ShopApp(),
    ),
  );
}

class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'event_box_flutter',
    theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
    home: const ShopPage(),
  );
}

const _products = ['Coffee', 'Tea', 'Cookies', 'Croissant'];

class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: [
          // Rebuilds only when the item count changes.
          EventBoxSelector<CartUpdated, int>(
            sticky: true,
            selector: (e) => e.items.length,
            initialValue: 0,
            builder: (context, count, _) => IconButton(
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const Icon(Icons.shopping_cart),
              ),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => const CartPage())),
            ),
          ),
        ],
      ),
      // Side effects only: never rebuilds.
      body: EventBoxListener<ItemAdded>(
        onEvent: (context, e) => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Added ${e.name}'))),
        child: ListView(
          children: [
            for (final product in _products)
              ListTile(
                title: Text(product),
                trailing: FilledButton(
                  onPressed: () => context.emitEvent(ItemAdded(product)),
                  child: const Text('Add'),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: EventBoxBuilder<CartUpdated>(
        sticky: true,
        builder: (context, e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            e == null || e.items.isEmpty
                ? 'Your cart is empty'
                : 'In your cart: ${e.items.join(', ')}',
          ),
        ),
      ),
    );
  }
}

/// Opened later, so it relies on the sticky CartUpdated event.
class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> with EventBoxStateMixin {
  List<String> _items = const [];

  @override
  void initState() {
    super.initState();
    onEventBox<CartUpdated>(
      (e) => setState(() => _items = e.items),
      sticky: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cart'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => emitToEventBox(const CartCleared()),
          ),
        ],
      ),
      body: _items.isEmpty
          ? const Center(child: Text('Nothing here yet'))
          : ListView(
              children: [
                for (final item in _items) ListTile(title: Text(item)),
              ],
            ),
    );
  }
}
