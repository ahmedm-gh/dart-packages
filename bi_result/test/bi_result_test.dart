import 'package:bi_result/bi_result.dart';
import 'package:test/test.dart';

void main() {
  const Result<int, String> value = Result(1);
  const Result<int, String> other = Result.other('error');

  group('construction', () {
    test('Result() creates a ValueResult', () {
      expect(value, isA<ValueResult<int, String>>());
      expect((value as ValueResult<int, String>).data, 1);
    });

    test('Result.other() creates an OtherResult with optional stack trace', () {
      final trace = StackTrace.current;
      final result = Result<int, String>.other('e', stackTrace: trace);
      expect(result, isA<OtherResult<int, String>>());
      expect((result as OtherResult<int, String>).data, 'e');
      expect(result.stackTrace, same(trace));
      expect((other as OtherResult<int, String>).stackTrace, isNull);
    });

    test('supports nullable value types', () {
      const Result<String?, String> done = Result(null);
      expect(done.isValue, isTrue);
      expect(done.valueOrNull, isNull);
    });
  });

  group('getters', () {
    test('isValue / isOther', () {
      expect(value.isValue, isTrue);
      expect(value.isOther, isFalse);
      expect(other.isValue, isFalse);
      expect(other.isOther, isTrue);
    });

    test('valueOrNull / otherOrNull', () {
      expect(value.valueOrNull, 1);
      expect(value.otherOrNull, isNull);
      expect(other.valueOrNull, isNull);
      expect(other.otherOrNull, 'error');
    });
  });

  group('pattern matching', () {
    String describe(Result<int, String> result) => switch (result) {
      ValueResult(:final data) => 'value $data',
      OtherResult(:final data) => 'other $data',
    };

    test('is exhaustive over both variants', () {
      expect(describe(value), 'value 1');
      expect(describe(other), 'other error');
    });
  });

  group('when', () {
    test('fires value and any on ValueResult', () {
      final calls = <String>[];
      value.when(
        value: (v) => calls.add('value $v'),
        other: (o) => calls.add('other $o'),
        any: (r) => calls.add('any ${identical(r, value)}'),
      );
      expect(calls, ['value 1', 'any true']);
    });

    test('fires other and any on OtherResult', () {
      final calls = <String>[];
      other.when(
        value: (v) => calls.add('value $v'),
        other: (o) => calls.add('other $o'),
        any: (r) => calls.add('any ${identical(r, other)}'),
      );
      expect(calls, ['other error', 'any true']);
    });

    test('all callbacks are optional', () {
      value.when();
      other.when();
    });
  });

  group('on', () {
    test('calls only the matching callback', () {
      final calls = <String>[];
      void record(Result<int, String> r) => r.on(
        value: (v) => calls.add('value $v'),
        other: (o) => calls.add('other $o'),
      );
      record(value);
      record(other);
      expect(calls, ['value 1', 'other error']);
    });
  });

  group('fold', () {
    test('applies the matching function', () {
      String f(Result<int, String> r) =>
          r.fold(value: (v) => 'v$v', other: (o) => 'o$o');
      expect(f(value), 'v1');
      expect(f(other), 'oerror');
    });
  });

  group('map', () {
    test('map transforms only values', () {
      expect(value.map((v) => v * 10).valueOrNull, 10);
      expect(other.map((v) => v * 10).otherOrNull, 'error');
    });

    test('mapOther transforms only others', () {
      expect(value.mapOther((o) => o.length).valueOrNull, 1);
      expect(other.mapOther((o) => o.length).otherOrNull, 5);
    });

    test('mapBoth transforms whichever side is present', () {
      Result<String, int> f(Result<int, String> r) =>
          r.mapBoth(value: (v) => '$v', other: (o) => o.length);
      expect(f(value).valueOrNull, '1');
      expect(f(other).otherOrNull, 5);
    });

    test('preserves the stack trace of an OtherResult', () {
      final trace = StackTrace.current;
      final r = Result<int, String>.other('e', stackTrace: trace);
      expect((r.map((v) => v) as OtherResult).stackTrace, same(trace));
      expect((r.mapOther((o) => o) as OtherResult).stackTrace, same(trace));
      expect(
        (r.mapBoth(value: (v) => v, other: (o) => o) as OtherResult).stackTrace,
        same(trace),
      );
      expect((r.flatMap(Result.new) as OtherResult).stackTrace, same(trace));
    });
  });

  group('flatMap', () {
    test('flatMap chains values and short-circuits others', () {
      expect(value.flatMap((v) => Result.other('x$v')).otherOrNull, 'x1');
      var called = false;
      final r = other.flatMap((v) {
        called = true;
        return Result(v);
      });
      expect(called, isFalse);
      expect(r.otherOrNull, 'error');
    });

    test('flatMapOther recovers others and passes values through', () {
      expect(other.flatMapOther((o) => Result(o.length)).valueOrNull, 5);
      expect(value.flatMapOther((o) => Result(o.length)).valueOrNull, 1);
    });

    test('flatMapBoth dispatches to the matching side', () {
      Result<String, String> f(Result<int, String> r) => r.flatMapBoth(
        value: (v) => Result.other('v$v'),
        other: (o) => Result(o),
      );
      expect(f(value).otherOrNull, 'v1');
      expect(f(other).valueOrNull, 'error');
    });
  });

  group('getOrElse', () {
    test('returns the value or the fallback', () {
      expect(value.getOrElse((_) => 0), 1);
      expect(other.getOrElse((o) => o.length), 5);
    });
  });

  group('getOrThrow', () {
    test('returns the value of a ValueResult', () {
      expect(value.getOrThrow(), 1);
    });

    test('throws the alternative data', () {
      expect(other.getOrThrow, throwsA('error'));
    });

    test('rethrows with the original stack trace', () {
      final error = FormatException('bad');
      final trace = StackTrace.current;
      final r = Result<int, FormatException>.other(error, stackTrace: trace);
      try {
        r.getOrThrow();
        fail('expected throw');
      } catch (e, s) {
        expect(e, same(error));
        expect(s.toString(), trace.toString());
      }
    });

    test('throws StateError when the alternative is null', () {
      const r = Result<int, String?>.other(null);
      expect(r.getOrThrow, throwsStateError);
    });
  });

  group('guard', () {
    test('wraps a returned value', () {
      final r = Result.guard(() => 42, onError: (e, s) => 'failed');
      expect(r.valueOrNull, 42);
    });

    test('captures a thrown error with its stack trace', () {
      final r = Result.guard<int, String>(
        () => int.parse('nope'),
        onError: (e, s) => e.runtimeType.toString(),
      );
      expect(r.otherOrNull, 'FormatException');
      expect((r as OtherResult).stackTrace, isNotNull);
    });
  });

  group('guardAsync', () {
    test('wraps an awaited value', () async {
      final r = await Result.guardAsync(
        () async => 'ok',
        onError: (e, s) => 'failed',
      );
      expect(r.valueOrNull, 'ok');
    });

    test('accepts a synchronous body', () async {
      final r = await Result.guardAsync(() => 7, onError: (e, s) => 'failed');
      expect(r.valueOrNull, 7);
    });

    test('captures a future that completes with an error', () async {
      final r = await Result.guardAsync<int, String>(
        () => Future.error(StateError('boom')),
        onError: (e, s) => (e as StateError).message,
      );
      expect(r.otherOrNull, 'boom');
      expect((r as OtherResult).stackTrace, isNotNull);
    });

    test('captures a synchronous throw inside the body', () async {
      final r = await Result.guardAsync<int, String>(
        () => throw ArgumentError('sync'),
        onError: (e, s) => 'caught',
      );
      expect(r.otherOrNull, 'caught');
    });
  });

  group('equality', () {
    test('ValueResults with equal data are equal', () {
      expect(Result<int, String>(1), Result<int, String>(1));
      expect(Result<int, String>(1).hashCode, Result<int, String>(1).hashCode);
      expect(Result<int, String>(1), isNot(Result<int, String>(2)));
    });

    test(
      'OtherResults with equal data are equal regardless of stack trace',
      () {
        final a = Result<int, String>.other(
          'e',
          stackTrace: StackTrace.current,
        );
        const b = Result<int, String>.other('e');
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      },
    );

    test('a ValueResult never equals an OtherResult', () {
      expect(
        Result<String, String>('x'),
        isNot(Result<String, String>.other('x')),
      );
    });
  });

  group('toString', () {
    test('describes the variant and data', () {
      expect(value.toString(), 'ValueResult(1)');
      expect(other.toString(), 'OtherResult(error)');
    });
  });
}
