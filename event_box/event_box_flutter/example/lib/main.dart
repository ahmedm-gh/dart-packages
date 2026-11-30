// A small shop built with `package:flutter/widgets.dart` only (no Material
// or Cupertino), showing every event_box_flutter widget.

import 'package:event_box_flutter/event_box_flutter.dart';
import 'package:flutter/widgets.dart';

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

const _accent = Color(0xFF6750A4);
const _surface = Color(0xFFF7F2FA);
const _products = ['Coffee', 'Tea', 'Cookies', 'Croissant'];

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
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'event_box_flutter',
      color: _accent,
      textStyle: const TextStyle(fontSize: 16, color: Color(0xFF1D1B20)),
      home: const ShopPage(),
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
          PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, __) => builder(context),
          ),
    );
  }
}

class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Page(
      title: 'Shop',
      action:
          // Rebuilds only when the item count changes.
          EventBoxSelector<CartUpdated, int>(
            sticky: true,
            selector: (e) => e.items.length,
            initialValue: 0,
            builder: (context, count, _) => Button(
              label: 'Cart ($count)',
              onTap: () => Navigator.of(context).push(
                PageRouteBuilder<void>(
                  pageBuilder: (_, __, ___) => const CartPage(),
                ),
              ),
            ),
          ),
      // Side effects only: never rebuilds.
      body: EventBoxListener<ItemAdded>(
        onEvent: (context, e) => showToast(context, 'Added ${e.name}'),
        child: ListView(
          children: [
            for (final product in _products)
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(product),
                    ),
                  ),
                  Button(
                    label: 'Add',
                    onTap: () => context.emitEvent(ItemAdded(product)),
                  ),
                  const SizedBox(width: 16),
                ],
              ),
          ],
        ),
      ),
      footer: EventBoxBuilder<CartUpdated>(
        sticky: true,
        builder: (context, e, _) => Text(
          e == null || e.items.isEmpty
              ? 'Your cart is empty'
              : 'In your cart: ${e.items.join(', ')}',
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
    return Page(
      title: 'Cart',
      leading: Button(label: 'Back', onTap: () => Navigator.of(context).pop()),
      action: Button(
        label: 'Clear',
        onTap: () => emitToEventBox(const CartCleared()),
      ),
      body: _items.isEmpty
          ? const Center(child: Text('Nothing here yet'))
          : ListView(
              children: [
                for (final item in _items)
                  Padding(padding: const EdgeInsets.all(16), child: Text(item)),
              ],
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// Minimal design system: plain widgets.
// -----------------------------------------------------------------------------

class Page extends StatelessWidget {
  const Page({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.action,
    this.footer,
  });

  final String title;
  final Widget body;
  final Widget? leading;
  final Widget? action;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final header = <Widget>[
      if (leading != null) leading!,
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      if (action != null) action!,
    ];

    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: header),
            ),
            Expanded(child: body),
            if (footer != null)
              ColoredBox(
                color: _surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(width: double.infinity, child: footer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class Button extends StatelessWidget {
  const Button({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _accent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [message] at the bottom of the screen for two seconds.
void showToast(BuildContext context, String message) {
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: 24,
      right: 24,
      bottom: 80,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF322F35),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(const Duration(seconds: 2), entry.remove);
}
