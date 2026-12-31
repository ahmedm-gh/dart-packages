import 'package:event_box_flutter/event_box_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class CartUpdated extends Event {
  final int items;
  const CartUpdated(this.items);
}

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

Widget app(EventBox box, Widget child) => EventBoxProvider.value(
      value: box,
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    );

/// Emits [event] from its build method.
class EmitOnBuild extends StatelessWidget {
  const EmitOnBuild(this.event, {super.key});
  final Event event;

  @override
  Widget build(BuildContext context) {
    context.emitEvent(event);
    return const SizedBox.shrink();
  }
}

class CartCounter extends StatefulWidget {
  const CartCounter({super.key, this.sticky = false, this.box});
  final bool sticky;
  final EventBox? box;

  @override
  State<CartCounter> createState() => _CartCounterState();
}

class _CartCounterState extends State<CartCounter> with EventBoxStateMixin {
  int items = -1;

  @override
  EventBox get eventBox => widget.box ?? super.eventBox;

  @override
  void initState() {
    super.initState();
    onEventBox<CartUpdated>(
      (e) => setState(() => items = e.items),
      sticky: widget.sticky,
    );
  }

  @override
  Widget build(BuildContext context) => Text('items: $items');
}

void main() {
  late EventBox box;

  setUp(() => box = EventBox());
  tearDown(() => box.destroy());

  group('EventBoxProvider', () {
    testWidgets('of and maybeOf find the provided box', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        app(
          box,
          Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(EventBoxProvider.of(captured), same(box));
      expect(EventBoxProvider.maybeOf(captured, listen: false), same(box));
      expect(captured.eventBox, same(box));
    });

    testWidgets('of throws a helpful FlutterError without a provider', (
      tester,
    ) async {
      late BuildContext captured;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      );

      expect(EventBoxProvider.maybeOf(captured), isNull);
      expect(
        () => EventBoxProvider.of(captured),
        throwsA(
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            contains('No EventBoxProvider found'),
          ),
        ),
      );
    });

    testWidgets('owns and destroys a created box', (tester) async {
      EventBox? created;
      await tester.pumpWidget(
        EventBoxProvider(
          create: () => created = EventBox(),
          child: const SizedBox.shrink(),
        ),
      );
      expect(created, isNotNull);
      expect(created!.isClosed, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(created!.isClosed, isTrue);
    });

    testWidgets('never destroys a value box', (tester) async {
      await tester.pumpWidget(app(box, const SizedBox.shrink()));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(box.isClosed, isFalse);
    });

    testWidgets('destroys its owned box when switched to a value', (
      tester,
    ) async {
      EventBox? created;
      await tester.pumpWidget(
        EventBoxProvider(
          key: const ValueKey('p'),
          create: () => created = EventBox(),
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pumpWidget(
        EventBoxProvider.value(
          key: const ValueKey('p'),
          value: box,
          child: const SizedBox.shrink(),
        ),
      );
      expect(created!.isClosed, isTrue);
      expect(box.isClosed, isFalse);
    });

    testWidgets('widgets move to a replaced box', (tester) async {
      final other = EventBox();
      addTearDown(other.destroy);
      Widget tree(EventBox b) => app(
            b,
            EventBoxBuilder<CartUpdated>(
              builder: (_, e, __) => Text('${e?.items}'),
            ),
          );

      await tester.pumpWidget(tree(box));
      await tester.pumpWidget(tree(other));

      box.emit(const CartUpdated(1));
      await tester.pump();
      expect(find.text('null'), findsOneWidget);

      other.emit(const CartUpdated(2));
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });
  });

  group('EventBoxListener', () {
    testWidgets('calls onEvent for the type and its subtypes', (tester) async {
      final received = <AuthEvent>[];
      await tester.pumpWidget(
        app(
          box,
          EventBoxListener<AuthEvent>(
            onEvent: (_, e) => received.add(e),
            child: const Text('child'),
          ),
        ),
      );

      box
        ..emit(const LoggedIn('a'))
        ..emit(const CartUpdated(1))
        ..emit(const LoggedOut());

      expect(received, hasLength(2));
      expect(find.text('child'), findsOneWidget);
    });

    testWidgets('listenWhen filters events', (tester) async {
      final received = <int>[];
      await tester.pumpWidget(
        app(
          box,
          EventBoxListener<CartUpdated>(
            listenWhen: (e) => e.items.isEven,
            onEvent: (_, e) => received.add(e.items),
          ),
        ),
      );

      for (var i = 1; i <= 4; i++) {
        box.emit(CartUpdated(i));
      }
      expect(received, [2, 4]);
    });

    testWidgets('delivers the sticky event after the first build', (
      tester,
    ) async {
      box.emit(const LoggedIn('a'), sticky: true);
      final received = <AuthEvent>[];
      await tester.pumpWidget(
        app(
          box,
          EventBoxListener<AuthEvent>(
            sticky: true,
            onEvent: (_, e) => received.add(e),
          ),
        ),
      );
      await tester.pump();

      expect(received.single, isA<LoggedIn>());
    });

    testWidgets('can show UI for an event emitted during build', (
      tester,
    ) async {
      // Inserting an overlay entry mid-build would throw.
      await tester.pumpWidget(
        app(
          box,
          Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => EventBoxListener<CartUpdated>(
                  onEvent: (context, e) => Overlay.of(context).insert(
                    OverlayEntry(builder: (_) => Text('added ${e.items}')),
                  ),
                  child: const EmitOnBuild(CartUpdated(5)),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('added 5'), findsOneWidget);
    });

    testWidgets('stops listening when removed', (tester) async {
      var count = 0;
      await tester.pumpWidget(
        app(box, EventBoxListener<CartUpdated>(onEvent: (_, __) => count++)),
      );
      await tester.pumpWidget(app(box, const SizedBox.shrink()));

      box.emit(const CartUpdated(1));
      expect(count, 0);
    });

    testWidgets('uses an explicit box without a provider', (tester) async {
      var count = 0;
      await tester.pumpWidget(
        EventBoxListener<CartUpdated>(box: box, onEvent: (_, __) => count++),
      );

      box.emit(const CartUpdated(1));
      expect(count, 1);
    });

    testWidgets('onError receives errors thrown by onEvent', (tester) async {
      final errors = <Object>[];
      await tester.pumpWidget(
        app(
          box,
          EventBoxListener<CartUpdated>(
            onEvent: (_, __) => throw StateError('boom'),
            onError: (error, _) => errors.add(error),
          ),
        ),
      );

      box.emit(const CartUpdated(1));
      expect(errors.single, isA<StateError>());
    });
  });

  group('EventBoxMultiListener', () {
    testWidgets('applies every listener to the child', (tester) async {
      final received = <String>[];
      await tester.pumpWidget(
        app(
          box,
          EventBoxMultiListener(
            listeners: [
              EventBoxListener<CartUpdated>(
                onEvent: (_, e) => received.add('cart ${e.items}'),
              ),
              EventBoxListener<LoggedOut>(
                onEvent: (_, __) => received.add('logout'),
              ),
            ],
            child: const Text('child'),
          ),
        ),
      );

      box
        ..emit(const CartUpdated(1))
        ..emit(const LoggedOut());

      expect(received, ['cart 1', 'logout']);
      expect(find.text('child'), findsOneWidget);
    });
  });

  group('EventBoxBuilder', () {
    testWidgets('builds with null, then with each event', (tester) async {
      await tester.pumpWidget(
        app(
          box,
          EventBoxBuilder<CartUpdated>(
            builder: (_, e, __) => Text('items: ${e?.items}'),
          ),
        ),
      );
      expect(find.text('items: null'), findsOneWidget);

      box.emit(const CartUpdated(3));
      await tester.pump();
      expect(find.text('items: 3'), findsOneWidget);
    });

    testWidgets('starts from initialEvent, then sticky', (tester) async {
      box.emit(const CartUpdated(7), sticky: true);
      await tester.pumpWidget(
        app(
          box,
          Column(
            children: [
              EventBoxBuilder<CartUpdated>(
                sticky: true,
                builder: (_, e, __) => Text('sticky: ${e?.items}'),
              ),
              EventBoxBuilder<CartUpdated>(
                sticky: true,
                initialEvent: const CartUpdated(1),
                builder: (_, e, __) => Text('initial: ${e?.items}'),
              ),
            ],
          ),
        ),
      );

      expect(find.text('sticky: 7'), findsOneWidget);
      expect(find.text('initial: 1'), findsOneWidget);
    });

    testWidgets('buildWhen skips rebuilds', (tester) async {
      var builds = 0;
      await tester.pumpWidget(
        app(
          box,
          EventBoxBuilder<CartUpdated>(
            buildWhen: (previous, current) => current.items > 10,
            builder: (_, e, __) {
              builds++;
              return Text('items: ${e?.items}');
            },
          ),
        ),
      );

      box.emit(const CartUpdated(5));
      await tester.pump();
      expect(builds, 1);

      box.emit(const CartUpdated(20));
      await tester.pump();
      expect(builds, 2);
      expect(find.text('items: 20'), findsOneWidget);
    });

    testWidgets('passes child through without rebuilding it', (tester) async {
      const child = Text('static');
      await tester.pumpWidget(
        app(
          box,
          EventBoxBuilder<CartUpdated>(child: child, builder: (_, __, c) => c!),
        ),
      );
      expect(find.text('static'), findsOneWidget);
    });

    testWidgets('an event emitted during build rebuilds after the frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          box,
          Column(
            children: [
              EventBoxBuilder<CartUpdated>(
                builder: (_, e, __) => Text('items: ${e?.items}'),
              ),
              const EmitOnBuild(CartUpdated(9)),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      await tester.pump();
      expect(find.text('items: 9'), findsOneWidget);
    });
  });

  group('EventBoxSelector', () {
    testWidgets('rebuilds only when the selected value changes', (
      tester,
    ) async {
      var builds = 0;
      await tester.pumpWidget(
        app(
          box,
          EventBoxSelector<CartUpdated, bool>(
            selector: (e) => e.items > 0,
            initialValue: false,
            builder: (_, hasItems, __) {
              builds++;
              return Text('has items: $hasItems');
            },
          ),
        ),
      );

      for (final items in [1, 2, 3]) {
        box.emit(CartUpdated(items));
        await tester.pump();
      }
      expect(builds, 2);
      expect(find.text('has items: true'), findsOneWidget);

      box.emit(const CartUpdated(0));
      await tester.pump();
      expect(builds, 3);
    });

    testWidgets('selects from the sticky event', (tester) async {
      box.emit(const CartUpdated(4), sticky: true);
      await tester.pumpWidget(
        app(
          box,
          EventBoxSelector<CartUpdated, int>(
            sticky: true,
            selector: (e) => e.items,
            initialValue: 0,
            builder: (_, items, __) => Text('$items'),
          ),
        ),
      );
      expect(find.text('4'), findsOneWidget);
    });
  });

  group('EventBoxStateMixin', () {
    testWidgets('handlers can call setState', (tester) async {
      await tester.pumpWidget(app(box, const CartCounter()));

      box.emit(const CartUpdated(2));
      await tester.pump();
      expect(find.text('items: 2'), findsOneWidget);
    });

    testWidgets('delivers the sticky event after initState', (tester) async {
      box.emit(const CartUpdated(6), sticky: true);
      await tester.pumpWidget(app(box, const CartCounter(sticky: true)));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('items: 6'), findsOneWidget);
    });

    testWidgets('cancels handlers on dispose', (tester) async {
      await tester.pumpWidget(app(box, const CartCounter()));
      await tester.pumpWidget(app(box, const SizedBox.shrink()));

      expect(() => box.emit(const CartUpdated(1)), returnsNormally);
      expect(tester.takeException(), isNull);
    });

    testWidgets('eventBox can be overridden', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CartCounter(box: box),
        ),
      );

      box.emit(const CartUpdated(8));
      await tester.pump();
      expect(find.text('items: 8'), findsOneWidget);
    });
  });

  group('EventValueNotifier', () {
    testWidgets('drives a ValueListenableBuilder', (tester) async {
      final notifier = box.notifier<CartUpdated>();
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<CartUpdated?>(
            valueListenable: notifier,
            builder: (_, e, __) => Text('items: ${e?.items}'),
          ),
        ),
      );
      expect(find.text('items: null'), findsOneWidget);

      box.emit(const CartUpdated(3));
      await tester.pump();
      expect(find.text('items: 3'), findsOneWidget);
    });

    test('starts from initialValue or sticky, and stops on dispose', () {
      box.emit(const CartUpdated(1), sticky: true);
      final sticky = box.notifier<CartUpdated>(sticky: true);
      final initial = EventValueNotifier<CartUpdated>(
        box,
        sticky: true,
        initialValue: const CartUpdated(5),
      );
      expect(sticky.value?.items, 1);
      expect(initial.value?.items, 5);

      var notified = 0;
      sticky.addListener(() => notified++);
      box.emit(const CartUpdated(2));
      expect(notified, 1);

      sticky.dispose();
      initial.dispose();
      box.emit(const CartUpdated(3));
      expect(sticky.value?.items, 2);
    });
  });

  group('EventBoxFlutterLoggers', () {
    test('debugPrint writes the record, error, and stack trace', () {
      final lines = <String?>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => lines.add(message);
      addTearDown(() => debugPrint = original);

      EventBoxFlutterLoggers.debugPrint(
        EventBoxLogRecord(
          level: EventBoxLogLevel.error,
          message: 'boom',
          tag: 'EventBox',
          error: StateError('bad'),
          stackTrace: StackTrace.current,
        ),
      );

      expect(lines, hasLength(3));
      expect(lines.first, '[EventBox] ERROR: boom');
    });
  });

  group('diagnostics', () {
    /// The properties the DevTools inspector shows for [target].
    List<String> describe(Diagnosticable target) => [
          for (final property in target.toDiagnosticsNode().getProperties())
            if (!property.isFiltered(DiagnosticLevel.info)) property.toString(),
        ];

    test('listener and multi-listener describe their settings', () {
      final listener = EventBoxListener<CartUpdated>(
        sticky: true,
        listenWhen: (_) => true,
        onEvent: (_, __) {},
      );
      expect(
        describe(listener),
        containsAll(['eventType: CartUpdated', 'sticky', 'has listenWhen']),
      );
      expect(
        describe(
          EventBoxMultiListener(
            listeners: [listener, listener],
            child: const SizedBox.shrink(),
          ),
        ),
        contains('listeners: 2'),
      );
    });

    testWidgets('builder and selector states expose the current value', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          box,
          Column(
            children: [
              EventBoxBuilder<CartUpdated>(
                builder: (_, e, __) => Text('${e?.items}'),
              ),
              EventBoxSelector<CartUpdated, int>(
                selector: (e) => e.items * 10,
                initialValue: 0,
                builder: (_, value, __) => Text('$value'),
              ),
            ],
          ),
        ),
      );
      box.emit(const CartUpdated(3));
      await tester.pump();

      final builderState = tester.state(
        find.byType(EventBoxBuilder<CartUpdated>),
      );
      final selectorState = tester.state(
        find.byType(EventBoxSelector<CartUpdated, int>),
      );
      expect(describe(builderState), contains(startsWith('event: ')));
      expect(describe(selectorState), contains('value: 30'));
    });

    test('provider describes whether it owns its box', () {
      expect(
        describe(
          EventBoxProvider(
            create: EventBox.new,
            child: const SizedBox.shrink(),
          ),
        ),
        contains('owns its box'),
      );
      expect(
        describe(
          EventBoxProvider.value(value: box, child: const SizedBox.shrink()),
        ),
        contains('external box'),
      );
    });
  });
}
