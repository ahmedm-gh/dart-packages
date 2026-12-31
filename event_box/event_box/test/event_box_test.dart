import 'dart:async';

import 'package:event_box/event_box.dart';
import 'package:test/test.dart';

class UserEvent extends Event {
  final String name;
  const UserEvent(this.name);
}

class UserLoggedIn extends UserEvent {
  const UserLoggedIn(super.name);
}

class UserLoggedOut extends UserEvent {
  const UserLoggedOut(super.name);
}

class CartUpdated extends Event {
  final int items;
  const CartUpdated(this.items);

  @override
  String get logMessage => 'CartUpdated($items)';
}

class Listener with EventBoxObserver {
  @override
  final EventBox eventBox;

  Listener(this.eventBox);
}

void main() {
  late EventBox box;

  setUp(() => box = EventBox());
  tearDown(() => box.destroy());

  group('EventBox', () {
    test('delivers events to listeners of the exact type', () {
      final received = <CartUpdated>[];
      box.events<CartUpdated>().listen(received.add);

      box.emit(const CartUpdated(1));
      box.emit(const CartUpdated(2));

      expect(received.map((e) => e.items), [1, 2]);
    });

    test('dispatches synchronously by default', () {
      var count = 0;
      box.events<CartUpdated>().listen((_) => count++);

      box.emit(const CartUpdated(1));

      expect(count, 1);
    });

    test('dispatches asynchronously when sync is false', () async {
      final asyncBox = EventBox(sync: false);
      addTearDown(asyncBox.destroy);
      var count = 0;
      asyncBox.events<CartUpdated>().listen((_) => count++);

      asyncBox.emit(const CartUpdated(1));
      expect(count, 0);

      await Future<void>.delayed(Duration.zero);
      expect(count, 1);
    });

    test('delivers subtype events to supertype listeners', () {
      final users = <UserEvent>[];
      final logins = <UserLoggedIn>[];
      box.events<UserEvent>().listen(users.add);
      box.events<UserLoggedIn>().listen(logins.add);

      box.emit(const UserLoggedIn('a'));
      box.emit(const UserLoggedOut('b'));
      box.emit(const CartUpdated(1));

      expect(users.map((e) => e.name), ['a', 'b']);
      expect(logins.map((e) => e.name), ['a']);
    });

    test('events<Event>() receives every event', () {
      final all = <Event>[];
      box.events<Event>().listen(all.add);

      box.emit(const UserLoggedIn('a'));
      box.emit(const CartUpdated(1));

      expect(all, hasLength(2));
    });

    test('listeners added after an emit still receive later events', () {
      final carts = <CartUpdated>[];
      final all = <Event>[];
      box.events<UserEvent>().listen((_) {});
      // Populates the dispatch cache for CartUpdated with no matches.
      box.emit(const CartUpdated(0));

      box.events<CartUpdated>().listen(carts.add);
      box.events<Event>().listen(all.add);
      box.emit(const CartUpdated(1));

      expect(carts.map((e) => e.items), [1]);
      expect(all, hasLength(1));
    });

    test('streams for the same type are shared broadcast streams', () {
      var a = 0;
      var b = 0;
      box.events<CartUpdated>().listen((_) => a++);
      box.events<CartUpdated>().listen((_) => b++);

      box.emit(const CartUpdated(1));

      expect(box.events<CartUpdated>().isBroadcast, isTrue);
      expect((a, b), (1, 1));
    });

    test('emitting with no listeners does nothing', () {
      expect(() => box.emit(const CartUpdated(1)), returnsNormally);
    });

    test('cancelled subscriptions stop receiving events', () {
      var count = 0;
      final sub = box.events<CartUpdated>().listen((_) => count++);
      box.emit(const CartUpdated(1));
      sub.cancel();
      box.emit(const CartUpdated(2));

      expect(count, 1);
    });

    test('listeners can emit other events while dispatching', () {
      final carts = <CartUpdated>[];
      box.events<CartUpdated>().listen(carts.add);
      box.events<UserLoggedIn>().listen((_) => box.emit(const CartUpdated(0)));

      box.emit(const UserLoggedIn('a'));

      expect(carts, hasLength(1));
    });

    group('destroy', () {
      test('closes all streams and marks the box closed', () async {
        final typedDone = Completer<void>();
        final allDone = Completer<void>();
        box.events<CartUpdated>().listen(null, onDone: typedDone.complete);
        box.events<Event>().listen(null, onDone: allDone.complete);

        box.destroy();

        expect(box.isClosed, isTrue);
        await typedDone.future;
        await allDone.future;
      });

      test('is idempotent', () {
        box.destroy();
        expect(box.destroy, returnsNormally);
      });

      test('emit after destroy is ignored', () {
        box.destroy();
        expect(() => box.emit(const CartUpdated(1)), returnsNormally);
      });

      test('events after destroy returns an empty stream', () async {
        box.destroy();
        expect(await box.events<CartUpdated>().isEmpty, isTrue);
      });

      test('can be called by a listener during dispatch', () async {
        final received = <Event>[];
        final done = Completer<void>();
        box.events<UserLoggedIn>().listen((_) => box.destroy());
        box.events<UserEvent>().listen(received.add);
        box.events<Event>().listen(received.add, onDone: done.complete);

        expect(() => box.emit(const UserLoggedIn('a')), returnsNormally);
        expect(box.isClosed, isTrue);
        // Remaining listeners are skipped once the box is destroyed.
        expect(received, isEmpty);
        await done.future;
      });

      test('can be called during a nested emit', () async {
        final done = Completer<void>();
        box.events<CartUpdated>().listen((_) => box.destroy());
        box.events<UserLoggedIn>().listen(
              (_) => box.emit(const CartUpdated(0)),
              onDone: done.complete,
            );

        expect(() => box.emit(const UserLoggedIn('a')), returnsNormally);
        await done.future;
      });
    });
  });

  group('logging', () {
    final records = <EventBoxLogRecord>[];

    setUp(() {
      records.clear();
      EventBox.globalLogger = records.add;
    });

    tearDown(() {
      EventBox.globalLogLevel = EventBoxLogLevel.warning;
      EventBox.globalLogger = EventBoxLoggers.developer;
      EventBox.globalErrorMapper = null;
    });

    test('skips debug records at the default level', () {
      box.events<CartUpdated>().listen((_) {});
      box.emit(const CartUpdated(1));
      Listener(box)
        ..onEventBox<UserEvent>((_) {})
        ..cancelEventBoxListeners();

      expect(records, isEmpty);
    });

    test('reports misuse at the default level', () {
      box.destroy();
      box.emit(const CartUpdated(1));

      expect(records.single.level, EventBoxLogLevel.error);
      expect(records.single.error, isA<EventBoxClosedError>());
      expect(records.single.stackTrace, isNotNull);
    });

    test('is silent when logLevel is off', () {
      EventBox.globalLogLevel = EventBoxLogLevel.off;
      box.destroy();
      box.emit(const CartUpdated(1));

      expect(records, isEmpty);
    });

    test('logs emits using Event.logMessage at debug level', () {
      EventBox.globalLogLevel = EventBoxLogLevel.debug;
      box.emit(const CartUpdated(3));

      expect(records.single.level, EventBoxLogLevel.debug);
      expect(records.single.message, 'Emitted CartUpdated(3)');
      expect(records.single.tag, 'EventBox');
      expect(
        records.single.toString(),
        '[EventBox] DEBUG: Emitted CartUpdated(3)',
      );
    });

    test('logs observer subscriptions and cancellations', () {
      EventBox.globalLogLevel = EventBoxLogLevel.debug;
      final listener = Listener(box)..onEventBox<CartUpdated>((_) {});
      listener.cancelEventBoxListeners();

      final tags = records.map((r) => r.tag);
      expect(tags.where((t) => t == 'EventBoxObserver'), hasLength(2));
    });

    test('built-in loggers write without throwing', () {
      EventBox.globalLogLevel = EventBoxLogLevel.debug;
      for (final logger in [
        EventBoxLoggers.developer,
        EventBoxLoggers.silent,
      ]) {
        EventBox.globalLogger = logger;
        expect(() => box.emit(const CartUpdated(1)), returnsNormally);
      }
    });

    test('console logger prints the record, error, and stack trace', () {
      final printed = <String>[];
      runZoned(
        () => EventBoxLoggers.console(
          EventBoxLogRecord(
            level: EventBoxLogLevel.error,
            message: 'boom',
            tag: 'EventBox',
            error: EventBoxClosedError(EventBoxOperation.emit),
            stackTrace: StackTrace.current,
          ),
        ),
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => printed.add(line),
        ),
      );

      expect(printed, hasLength(3));
      expect(printed[0], '[EventBox] ERROR: boom');
      expect(printed[1], contains('Cannot emit on a destroyed EventBox.'));
    });
  });

  group('errors', () {
    final errors = <Object?>[];

    setUp(() {
      errors.clear();
      EventBox.globalLogger = (record) => errors.add(record.error);
    });

    tearDown(() {
      EventBox.globalLogger = EventBoxLoggers.developer;
      EventBox.globalErrorMapper = null;
    });

    test('closed errors carry the rejected operation', () {
      box.destroy();
      box.emit(const CartUpdated(1));
      box.events<CartUpdated>();

      expect(errors.cast<EventBoxClosedError>().map((e) => e.operation), [
        EventBoxOperation.emit,
        EventBoxOperation.listen,
      ]);
    });

    test('errorMapper converts every reported error', () {
      EventBox.globalErrorMapper = (error) => switch (error) {
            EventBoxClosedError(:final operation) => 'closed:${operation.name}',
            EventBoxListenerError() => 'listener',
            EventBoxDuplicateHandlerError() => 'duplicate',
            EventBoxLeakedSubscriptionsError() => 'leak',
          };
      box.destroy();
      box.emit(const CartUpdated(1));

      expect(errors, ['closed:emit']);
    });

    test('errorMapper returning null keeps the default error', () {
      EventBox.globalErrorMapper = (error) => null;
      box.destroy();
      box.emit(const CartUpdated(1));

      expect(errors.single, isA<EventBoxClosedError>());
    });

    test('setting errorMapper to null restores the default errors', () {
      EventBox.globalErrorMapper = (error) => 'mapped';
      EventBox.globalErrorMapper = null;

      final error = EventBoxClosedError(EventBoxOperation.emit);
      expect(box.mapError(error), same(error));
    });

    test('duplicate handler error is thrown through the mapper', () {
      EventBox.globalErrorMapper = (error) => FormatException(error.message);
      final listener = Listener(box)..onEventBox<CartUpdated>((_) {});
      addTearDown(listener.cancelEventBoxListeners);

      expect(
        () => listener.onEventBox<CartUpdated>((_) {}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('onEventBox<CartUpdated> was called multiple times'),
          ),
        ),
      );
    });

    test('leaked subscriptions error lists the subscription ids', () {
      final error = EventBoxLeakedSubscriptionsError([1, 2]);

      expect(error.subscriptionIds, [1, 2]);
      expect(() => error.subscriptionIds.add(3), throwsUnsupportedError);
      expect(error.toString(), contains('Leaked 2 subscription(s)'));
      expect(error.toString(), contains('[#1, #2]'));
    });

    test('every error is an EventBoxError', () {
      final errors = <EventBoxError>[
        EventBoxClosedError(EventBoxOperation.listen),
        EventBoxDuplicateHandlerError(eventType: Event, observerType: Listener),
        EventBoxLeakedSubscriptionsError(const []),
      ];
      expect(errors, everyElement(isA<Error>()));
    });
  });

  group('EventBoxObserver', () {
    test('onEventBox receives events of the registered type', () {
      final listener = Listener(box);
      final received = <UserEvent>[];
      listener.onEventBox<UserEvent>(received.add);

      box.emit(const UserLoggedIn('a'));

      expect(received.single.name, 'a');
      listener.cancelEventBoxListeners();
    });

    test('emitToEventBox emits on the observed box', () {
      final listener = Listener(box);
      final received = <CartUpdated>[];
      box.events<CartUpdated>().listen(received.add);

      listener.emitToEventBox(const CartUpdated(5));

      expect(received.single.items, 5);
    });

    test('cancelEventBoxListeners stops every handler', () {
      final listener = Listener(box);
      var count = 0;
      listener
        ..onEventBox<CartUpdated>((_) => count++)
        ..onEventBox<UserEvent>((_) => count++);

      listener.cancelEventBoxListeners();
      box.emit(const CartUpdated(1));
      box.emit(const UserLoggedIn('a'));

      expect(count, 0);
    });

    test('registering two handlers for one type throws in debug mode', () {
      final listener = Listener(box)..onEventBox<CartUpdated>((_) {});

      expect(
        () => listener.onEventBox<CartUpdated>((_) {}),
        throwsA(isA<EventBoxDuplicateHandlerError>()),
      );
      listener.cancelEventBoxListeners();
    });

    test('handlers can be registered again after cancelling', () {
      final listener = Listener(box);
      var count = 0;
      listener
        ..onEventBox<CartUpdated>((_) {})
        ..cancelEventBoxListeners()
        ..onEventBox<CartUpdated>((_) => count++);

      box.emit(const CartUpdated(1));

      expect(count, 1);
      listener.cancelEventBoxListeners();
    });

    test('each observer has a unique id', () {
      expect(Listener(box).id, isNot(Listener(box).id));
    });

    test('onEventBox returns a subscription that can be cancelled alone', () {
      final listener = Listener(box);
      addTearDown(listener.cancelEventBoxListeners);
      var carts = 0;
      var users = 0;
      final sub = listener.onEventBox<CartUpdated>((_) => carts++);
      listener.onEventBox<UserEvent>((_) => users++);

      sub.cancel();
      box
        ..emit(const CartUpdated(1))
        ..emit(const UserLoggedIn('a'));

      expect((carts, users), (0, 1));
    });

    test('a cancelled type can be registered again', () {
      final listener = Listener(box);
      addTearDown(listener.cancelEventBoxListeners);
      listener.onEventBox<CartUpdated>((_) {}).cancel();

      expect(() => listener.onEventBox<CartUpdated>((_) {}), returnsNormally);
    });

    test('supports sticky and onError', () {
      final listener = Listener(box);
      addTearDown(listener.cancelEventBoxListeners);
      final errors = <Object>[];
      box.emit(const CartUpdated(4), sticky: true);

      listener.onEventBox<CartUpdated>(
        (_) => throw StateError('boom'),
        onError: (error, _) => errors.add(error),
        sticky: true,
      );

      expect(errors.single, isA<StateError>());
    });

    test('emitToEventBox can emit sticky events', () {
      Listener(box).emitToEventBox(const CartUpdated(9), sticky: true);
      expect(box.stickyEvent<CartUpdated>()?.items, 9);
    });
  });

  group('on (direct handlers)', () {
    test('receives the exact type and subtypes', () {
      final users = <String>[];
      box.on<UserEvent>((e) => users.add(e.name));

      box.emit(const UserLoggedIn('a'));
      box.emit(const UserLoggedOut('b'));
      box.emit(const CartUpdated(1));

      expect(users, ['a', 'b']);
    });

    test('on<Event> receives every event', () {
      var count = 0;
      box.on<Event>((_) => count++);

      box.emit(const UserLoggedIn('a'));
      box.emit(const CartUpdated(1));

      expect(count, 2);
    });

    test('delivers in registration order, handlers before streams', () {
      final order = <String>[];
      box.events<CartUpdated>().listen((_) => order.add('stream'));
      box.on<CartUpdated>((_) => order.add('first'));
      box.on<CartUpdated>((_) => order.add('second'));

      box.emit(const CartUpdated(1));

      expect(order, ['first', 'second', 'stream']);
    });

    test('cancel stops delivery and is idempotent', () {
      var count = 0;
      final sub = box.on<CartUpdated>((_) => count++);
      expect(sub.isActive, isTrue);

      box.emit(const CartUpdated(1));
      sub
        ..cancel()
        ..cancel();
      box.emit(const CartUpdated(2));

      expect(count, 1);
      expect(sub.isActive, isFalse);
    });

    test('a handler can cancel another handler during dispatch', () {
      var secondCalls = 0;
      late EventBoxSubscription second;
      box.on<CartUpdated>((_) => second.cancel());
      second = box.on<CartUpdated>((_) => secondCalls++);

      box.emit(const CartUpdated(1));

      expect(secondCalls, 0);
    });

    test('a handler added during dispatch gets the next event', () {
      var lateCalls = 0;
      box.on<CartUpdated>((_) {
        box.on<CartUpdated>((_) => lateCalls++);
      });

      box.emit(const CartUpdated(1));
      expect(lateCalls, 0);
      box.emit(const CartUpdated(2));
      expect(lateCalls, 1);
    });

    test('a new type registered after an emit is picked up', () {
      var count = 0;
      box.on<UserEvent>((_) {});
      box.emit(const CartUpdated(0)); // caches "no match" for CartUpdated

      box.on<CartUpdated>((_) => count++);
      box.emit(const CartUpdated(1));

      expect(count, 1);
    });

    test('is delivered in a microtask when sync is false', () async {
      final asyncBox = EventBox(sync: false);
      addTearDown(asyncBox.destroy);
      final order = <int>[];
      asyncBox.on<CartUpdated>((e) => order.add(e.items));

      asyncBox
        ..emit(const CartUpdated(1))
        ..emit(const CartUpdated(2));
      expect(order, isEmpty);

      await Future<void>.delayed(Duration.zero);
      expect(order, [1, 2]);
    });

    test('destroy deactivates subscriptions', () {
      final sub = box.on<CartUpdated>((_) {});
      box.destroy();
      expect(sub.isActive, isFalse);
    });

    test('returns an inactive subscription on a destroyed box', () {
      box.destroy();
      final sub = box.on<CartUpdated>((_) {});
      expect(sub.isActive, isFalse);
      expect(sub.cancel, returnsNormally);
    });
  });

  group('listener errors', () {
    final records = <EventBoxLogRecord>[];

    setUp(() {
      records.clear();
      EventBox.globalLogger = records.add;
    });

    tearDown(() => EventBox.globalLogger = EventBoxLoggers.developer);

    test('onError receives the error and other handlers still run', () {
      final errors = <Object>[];
      var after = 0;
      box.on<CartUpdated>(
        (_) => throw StateError('boom'),
        onError: (error, _) => errors.add(error),
      );
      box.on<CartUpdated>((_) => after++);

      box.emit(const CartUpdated(1));

      expect(errors.single, isA<StateError>());
      expect(after, 1);
      expect(records, isEmpty);
    });

    test('without onError, the error is logged and sent to the zone', () {
      final zoneErrors = <Object>[];
      var after = 0;
      runZonedGuarded(() {
        box.on<CartUpdated>((_) => throw StateError('boom'));
        box.on<CartUpdated>((_) => after++);
        box.emit(const CartUpdated(7));
      }, (error, _) => zoneErrors.add(error));

      expect(after, 1);
      expect(zoneErrors.single, isA<StateError>());
      final error = records.single.error as EventBoxListenerError;
      expect(error.event, isA<CartUpdated>());
      expect(error.cause, isA<StateError>());
      expect(error.message, contains('CartUpdated(7)'));
    });
  });

  group('stream re-entrancy', () {
    test('a stream listener can emit the same type it listens to', () {
      final received = <int>[];
      box.events<CartUpdated>().listen((e) {
        received.add(e.items);
        if (e.items < 3) box.emit(CartUpdated(e.items + 1));
      });

      box.emit(const CartUpdated(1));

      // Re-entrant events are queued and delivered after the current one.
      expect(received, [1, 2, 3]);
    });
  });

  group('sticky events', () {
    test('on(sticky: true) receives the latest matching sticky event', () {
      box.emit(const UserLoggedIn('a'), sticky: true);
      box.emit(const UserLoggedOut('b'), sticky: true);

      final received = <String>[];
      box.on<UserEvent>((e) => received.add(e.name), sticky: true);
      box.on<UserLoggedIn>((e) => received.add('in:${e.name}'), sticky: true);

      expect(received, ['b', 'in:a']);
    });

    test('non-sticky listeners and emits ignore sticky storage', () {
      box.emit(const CartUpdated(1));
      box.emit(const CartUpdated(2), sticky: true);

      var count = 0;
      box.on<CartUpdated>((_) => count++);
      expect(count, 0);
      expect(box.stickyEvent<CartUpdated>()?.items, 2);
    });

    test('re-emitting a type makes it the latest sticky event', () {
      box.emit(const UserLoggedIn('a'), sticky: true);
      box.emit(const UserLoggedOut('b'), sticky: true);
      box.emit(const UserLoggedIn('c'), sticky: true);

      expect(box.stickyEvent<UserEvent>()?.name, 'c');
    });

    test(
      'events(sticky: true) replays the sticky event to each listener',
      () async {
        box.emit(const CartUpdated(1), sticky: true);
        final stream = box.events<CartUpdated>(sticky: true);

        final a = <int>[];
        final b = <int>[];
        stream.listen((e) => a.add(e.items));
        stream.listen((e) => b.add(e.items));
        box.emit(const CartUpdated(2));
        await Future<void>.delayed(Duration.zero);

        expect(a, [1, 2]);
        expect(b, [1, 2]);
        expect(stream.isBroadcast, isTrue);
      },
    );

    test('sticky streams close when the box is destroyed', () async {
      final done = Completer<void>();
      box.events<CartUpdated>(sticky: true).listen(null, onDone: done.complete);
      box.destroy();
      await done.future;
    });

    test('removeSticky and clearSticky', () {
      box.emit(const UserLoggedIn('a'), sticky: true);
      box.emit(const CartUpdated(1), sticky: true);

      expect(box.removeSticky<UserEvent>()?.name, 'a');
      expect(box.stickyEvent<UserEvent>(), isNull);
      expect(box.removeSticky<UserEvent>(), isNull);
      expect(box.stickyEvent<CartUpdated>(), isNotNull);

      box.clearSticky();
      expect(box.stickyEvent<Event>(), isNull);
    });

    test('destroy clears sticky events', () {
      box.emit(const CartUpdated(1), sticky: true);
      box.destroy();
      expect(box.stickyEvent<CartUpdated>(), isNull);
    });

    test('sticky delivery is async when sync is false', () async {
      final asyncBox = EventBox(sync: false);
      addTearDown(asyncBox.destroy);
      asyncBox.emit(const CartUpdated(1), sticky: true);
      var count = 0;
      asyncBox.on<CartUpdated>((_) => count++, sticky: true);

      expect(count, 0);
      await Future<void>.delayed(Duration.zero);
      expect(count, 1);
    });
  });

  group('interceptors', () {
    test('can observe, drop, and replace events', () {
      final seen = <Event>[];
      final carts = <int>[];
      final interceptedBox = EventBox(
        interceptors: [
          (e) {
            seen.add(e);
            return e;
          },
          (e) => e is CartUpdated && e.items < 0 ? null : e,
          (e) => e is CartUpdated ? CartUpdated(e.items * 10) : e,
        ],
      );
      addTearDown(interceptedBox.destroy);
      interceptedBox.on<CartUpdated>((e) => carts.add(e.items));

      interceptedBox
        ..emit(const CartUpdated(1))
        ..emit(const CartUpdated(-1));

      expect(seen, hasLength(2));
      expect(carts, [10]);
    });

    test('replaced events are routed by their new type', () {
      final users = <String>[];
      box
        ..addInterceptor((e) => e is CartUpdated ? const UserLoggedIn('x') : e)
        ..on<UserEvent>((e) => users.add(e.name));

      box.emit(const CartUpdated(1));

      expect(users, ['x']);
    });

    test('sticky storage keeps the intercepted event', () {
      box.addInterceptor(
        (e) => e is CartUpdated ? CartUpdated(e.items + 1) : e,
      );
      box.emit(const CartUpdated(1), sticky: true);
      expect(box.stickyEvent<CartUpdated>()?.items, 2);
    });

    test('removeInterceptor', () {
      Event? drop(Event e) => null;
      var count = 0;
      box
        ..addInterceptor(drop)
        ..on<CartUpdated>((_) => count++);

      box.emit(const CartUpdated(1));
      expect(box.removeInterceptor(drop), isTrue);
      expect(box.removeInterceptor(drop), isFalse);
      box.emit(const CartUpdated(2));

      expect(count, 1);
    });
  });

  group('per-box settings', () {
    tearDown(() {
      EventBox.globalLogLevel = EventBoxLogLevel.warning;
      EventBox.globalLogger = EventBoxLoggers.developer;
      EventBox.globalErrorMapper = null;
    });

    test('override the global settings for one box only', () {
      final global = <EventBoxLogRecord>[];
      final local = <EventBoxLogRecord>[];
      EventBox.globalLogger = global.add;

      final custom = EventBox(
        logLevel: EventBoxLogLevel.debug,
        logger: local.add,
        errorMapper: (e) => 'mapped',
      );
      custom
        ..emit(const CartUpdated(1))
        ..destroy()
        ..emit(const CartUpdated(2));
      box.destroy();
      box.emit(const CartUpdated(3));

      expect(local.map((r) => r.level), [
        EventBoxLogLevel.debug, // Emitted
        EventBoxLogLevel.debug, // Destroyed
        EventBoxLogLevel.error, // emit after destroy
      ]);
      expect(local.last.error, 'mapped');
      expect(global.single.error, isA<EventBoxClosedError>());
    });

    test('fall back to the global settings, read at use time', () {
      final records = <EventBoxLogRecord>[];
      expect(box.logLevel, EventBoxLogLevel.warning);
      expect(box.errorMapper, isNull);

      EventBox.globalLogger = records.add;
      EventBox.globalLogLevel = EventBoxLogLevel.debug;
      box.emit(const CartUpdated(1));

      expect(box.logLevel, EventBoxLogLevel.debug);
      expect(box.logger, same(EventBox.globalLogger));
      expect(records, hasLength(1));
    });
  });
}
