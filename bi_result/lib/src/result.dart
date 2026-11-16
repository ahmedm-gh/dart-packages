import 'dart:async';

/// A discriminated union of [ValueResult] (success) or [OtherResult] (error/fallback).
///
/// [V] is the primary success type; [O] is the alternative error/fallback type.
///
/// ```dart
/// Result<int, String> result;
///
/// // either assign the value
/// result = Result(42);
///
/// // or other
/// result = Result.other('error');
/// ```
///
/// Because [Result] is `sealed`, it can be matched exhaustively:
///
/// ```dart
/// final message = switch (result) {
///   ValueResult(:final data) => 'Got $data',
///   OtherResult(:final data) => 'Failed: $data',
/// };
/// ```
sealed class Result<V, O> {
  const Result._();

  /// Creates a primary [ValueResult] wrapping [data].
  const factory Result(V data) = ValueResult._;

  /// Creates an alternative [OtherResult] wrapping [data], with an optional [stackTrace].
  const factory Result.other(O data, {StackTrace? stackTrace}) = OtherResult._;

  /// Runs [body] and wraps its return value in a [ValueResult].
  ///
  /// If [body] throws, the error and its stack trace are passed to [onError],
  /// and the outcome is returned as an [OtherResult] carrying that stack trace.
  ///
  /// ```dart
  /// final port = Result.guard(
  ///   () => int.parse(input),
  ///   onError: (error, stackTrace) => 'Invalid port: $input',
  /// );
  /// ```
  static Result<V, O> guard<V, O>(
    V Function() body, {
    required O Function(Object error, StackTrace stackTrace) onError,
  }) {
    try {
      return ValueResult._(body());
    } catch (error, stackTrace) {
      return OtherResult._(onError(error, stackTrace), stackTrace: stackTrace);
    }
  }

  /// Asynchronous variant of [guard].
  ///
  /// Awaits [body] and wraps its value in a [ValueResult]. If [body] throws or
  /// its future completes with an error, the error is passed to [onError] and
  /// the outcome is returned as an [OtherResult] carrying the stack trace.
  ///
  /// ```dart
  /// Future<Result<User, Failure>> getUser(String id) => Result.guardAsync(
  ///   () => api.fetchUser(id),
  ///   onError: (error, stackTrace) => Failure.network(error, stackTrace: stackTrace),
  /// );
  /// ```
  static Future<Result<V, O>> guardAsync<V, O>(
    FutureOr<V> Function() body, {
    required O Function(Object error, StackTrace stackTrace) onError,
  }) async {
    try {
      return ValueResult._(await body());
    } catch (error, stackTrace) {
      return OtherResult._(onError(error, stackTrace), stackTrace: stackTrace);
    }
  }

  /// Calls [value], [other], and/or [any] depending on the variant.
  ///
  /// Multiple callbacks may fire:
  /// - On a [ValueResult], both [value] and [any] fire.
  /// - On an [OtherResult], both [other] and [any] fire.
  ///
  /// All parameters are optional.
  void when({
    void Function(V value)? value,
    void Function(O other)? other,
    void Function(Result<V, O> any)? any,
  });

  /// Calls [value] on a [ValueResult], or [other] on an [OtherResult].
  ///
  /// Unlike [when], both callbacks are required, so every case is handled.
  void on({
    required void Function(V value) value,
    required void Function(O other) other,
  });

  /// Reduces the [Result] to a single value by applying either [value] or [other].
  R fold<R>({
    required R Function(V value) value,
    required R Function(O other) other,
  });

  /// Maps a [ValueResult] success value to [V2] using [mapper].
  Result<V2, O> map<V2>(V2 Function(V value) mapper);

  /// Maps an [OtherResult] alternative value to [O2] using [mapper].
  Result<V, O2> mapOther<O2>(O2 Function(O other) mapper);

  /// Maps a [ValueResult] to [V2] via [value], or an [OtherResult] to [O2] via [other].
  Result<V2, O2> mapBoth<V2, O2>({
    required V2 Function(V value) value,
    required O2 Function(O other) other,
  });

  /// Maps a [ValueResult] success value to a new [Result] using [mapper].
  Result<V2, O> flatMap<V2>(Result<V2, O> Function(V value) mapper);

  /// Maps an [OtherResult] alternative value to a new [Result] using [mapper].
  Result<V, O2> flatMapOther<O2>(Result<V, O2> Function(O other) mapper);

  /// Maps a [ValueResult] to a new result using [value], or an [OtherResult] using [other].
  Result<V2, O2> flatMapBoth<V2, O2>({
    required Result<V2, O2> Function(V value) value,
    required Result<V2, O2> Function(O other) other,
  });

  /// Returns the primary value, or the result of [fallback] if this is an [OtherResult].
  V getOrElse(V Function(O other) fallback);

  /// Returns the primary value, or throws if this is an [OtherResult].
  ///
  /// The alternative data is thrown as-is, together with the original
  /// [OtherResult.stackTrace] when one was captured. A `null` alternative
  /// throws a [StateError] instead.
  V getOrThrow();

  /// Whether this is a [ValueResult].
  bool get isValue;

  /// Whether this is an [OtherResult].
  bool get isOther;

  /// The primary data, or `null` if this is an [OtherResult].
  ///
  /// When [V] is nullable, prefer [isValue] or a `switch` to tell a `null`
  /// value apart from an [OtherResult].
  V? get valueOrNull;

  /// The alternative data, or `null` if this is a [ValueResult].
  O? get otherOrNull;
}

/// A [Result] holding a primary value - typically a success outcome.
///
/// Constructed via [Result.new]: `Result(1)`
///
/// Two [ValueResult]s are equal when their [data] is equal.
final class ValueResult<V, O> extends Result<V, O> {
  const ValueResult._(this.data) : super._();

  /// The wrapped primary value.
  final V data;

  @pragma('vm:prefer-inline')
  @override
  bool get isValue => true;

  @pragma('vm:prefer-inline')
  @override
  bool get isOther => false;

  @pragma('vm:prefer-inline')
  @override
  V? get valueOrNull => data;

  @pragma('vm:prefer-inline')
  @override
  O? get otherOrNull => null;

  /// Calls [value] then [any].
  @override
  void when({
    void Function(V value)? value,
    void Function(O other)? other,
    void Function(Result<V, O> any)? any,
  }) {
    if (value != null) value(data);
    if (any != null) any(this);
  }

  @pragma('vm:prefer-inline')
  @override
  void on({
    required void Function(V value) value,
    required void Function(O other) other,
  }) {
    value(data);
  }

  @pragma('vm:prefer-inline')
  @override
  R fold<R>({
    required R Function(V value) value,
    required R Function(O other) other,
  }) {
    return value(data);
  }

  @override
  Result<V2, O2> mapBoth<V2, O2>({
    required V2 Function(V value) value,
    required O2 Function(O other) other,
  }) {
    return ValueResult._(value(data));
  }

  @override
  Result<V2, O> map<V2>(V2 Function(V value) mapper) {
    return ValueResult._(mapper(data));
  }

  @override
  Result<V, O2> mapOther<O2>(O2 Function(O other) mapper) {
    return ValueResult._(data);
  }

  @pragma('vm:prefer-inline')
  @override
  Result<V2, O2> flatMapBoth<V2, O2>({
    required Result<V2, O2> Function(V value) value,
    required Result<V2, O2> Function(O other) other,
  }) {
    return value(data);
  }

  @override
  Result<V2, O> flatMap<V2>(Result<V2, O> Function(V value) mapper) {
    return mapper(data);
  }

  @override
  Result<V, O2> flatMapOther<O2>(Result<V, O2> Function(O other) mapper) {
    return ValueResult._(data);
  }

  @pragma('vm:prefer-inline')
  @override
  V getOrElse(V Function(O other) fallback) {
    return data;
  }

  @pragma('vm:prefer-inline')
  @override
  V getOrThrow() {
    return data;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is ValueResult && other.data == data;
  }

  @override
  int get hashCode => Object.hash(ValueResult, data);

  @override
  String toString() {
    return 'ValueResult($data)';
  }
}

/// A [Result] holding an alternative value - typically an error or fallback.
///
/// Constructed via [Result.other]: `Result.other('something went wrong')`
///
/// Two [OtherResult]s are equal when their [data] is equal; the [stackTrace]
/// is diagnostic only and does not take part in equality.
final class OtherResult<V, O> extends Result<V, O> {
  const OtherResult._(this.data, {this.stackTrace}) : super._();

  /// The wrapped alternative value.
  final O data;

  /// Optional stack trace, useful when [OtherResult] represents a caught exception.
  final StackTrace? stackTrace;

  @pragma('vm:prefer-inline')
  @override
  bool get isValue => false;

  @pragma('vm:prefer-inline')
  @override
  bool get isOther => true;

  @pragma('vm:prefer-inline')
  @override
  V? get valueOrNull => null;

  @pragma('vm:prefer-inline')
  @override
  O? get otherOrNull => data;

  /// Calls [other] then [any].
  @override
  void when({
    void Function(V value)? value,
    void Function(O other)? other,
    void Function(Result<V, O> any)? any,
  }) {
    if (other != null) other(data);
    if (any != null) any(this);
  }

  @pragma('vm:prefer-inline')
  @override
  void on({
    required void Function(V value) value,
    required void Function(O other) other,
  }) {
    other(data);
  }

  @pragma('vm:prefer-inline')
  @override
  R fold<R>({
    required R Function(V value) value,
    required R Function(O other) other,
  }) {
    return other(data);
  }

  @override
  Result<V2, O2> mapBoth<V2, O2>({
    required V2 Function(V value) value,
    required O2 Function(O other) other,
  }) {
    return OtherResult._(other(data), stackTrace: stackTrace);
  }

  @override
  Result<V2, O> map<V2>(V2 Function(V value) mapper) {
    return OtherResult._(data, stackTrace: stackTrace);
  }

  @override
  Result<V, O2> mapOther<O2>(O2 Function(O other) mapper) {
    return OtherResult._(mapper(data), stackTrace: stackTrace);
  }

  @pragma('vm:prefer-inline')
  @override
  Result<V2, O2> flatMapBoth<V2, O2>({
    required Result<V2, O2> Function(V value) value,
    required Result<V2, O2> Function(O other) other,
  }) {
    return other(data);
  }

  @override
  Result<V2, O> flatMap<V2>(Result<V2, O> Function(V value) mapper) {
    return OtherResult._(data, stackTrace: stackTrace);
  }

  @override
  Result<V, O2> flatMapOther<O2>(Result<V, O2> Function(O other) mapper) {
    return mapper(data);
  }

  @pragma('vm:prefer-inline')
  @override
  V getOrElse(V Function(O other) fallback) {
    return fallback(data);
  }

  @override
  V getOrThrow() {
    final error = data;
    if (error == null) {
      throw StateError('Called getOrThrow() on an OtherResult holding null.');
    }
    final trace = stackTrace;
    if (trace == null) throw error;
    Error.throwWithStackTrace(error, trace);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is OtherResult && other.data == data;
  }

  @override
  int get hashCode => Object.hash(OtherResult, data);

  @override
  String toString() {
    return 'OtherResult($data)';
  }
}
