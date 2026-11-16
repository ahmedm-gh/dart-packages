# bi_result

[![pub package](https://img.shields.io/pub/v/bi_result.svg)](https://pub.dev/packages/bi_result)
[![Star on GitHub](https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github)](https://github.com/ahmedm-gh/dart-packages)
[![GitHub](https://img.shields.io/badge/GitHub-ahmedm--gh-blue?logo=github)](https://github.com/ahmedm-gh)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-pink?logo=github)](https://github.com/sponsors/ahmedm-gh)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg)](https://opensource.org/licenses/MIT)

A zero-dependency, sealed `Result<V, O>` type for Dart: return either a success value or an error/fallback value without throwing, and handle both cases explicitly with exhaustive pattern matching.

---

## Features

- **Sealed Union**: `Result<V, O>` is either a `ValueResult` (success) or an `OtherResult` (error/fallback), so `switch` expressions are checked for exhaustiveness by the compiler.
- **Functional Combinators**: `fold`, `map`, `mapOther`, `mapBoth`, `flatMap`, `flatMapOther`, `flatMapBoth`, and `getOrElse`.
- **Exception Capture**: `Result.guard` and `Result.guardAsync` turn thrown exceptions into an `OtherResult` that keeps the original stack trace.
- **Stack Trace Preservation**: An `OtherResult` can carry a `StackTrace`, which is kept through every transformation and rethrown by `getOrThrow`.
- **Value Equality**: `Result(1) == Result(1)`, which makes results easy to compare in tests and state objects.
- **Const Constructors**: `const Result(null)` and `const Result.other(...)` for allocation-free constants.
- **Zero Dependencies**: Pure Dart with no third-party runtime dependencies. Works on every platform, including Web and WASM.
- **Blazing Fast**: Variant dispatch is a virtual call with no type checks, and hot paths are marked for inlining.

---

## Getting Started

### Installation

Add `bi_result` to your `pubspec.yaml`:

```yaml
dependencies:
  bi_result: ^1.0.0
```

Or run:

```bash
dart pub add bi_result
# or for Flutter
flutter pub add bi_result
```

### Import

```dart
import 'package:bi_result/bi_result.dart';
```

---

## Usage

### 1. Basic Usage

```dart
import 'package:bi_result/bi_result.dart';

Result<int, String> parseAge(String input) {
  final age = int.tryParse(input);
  if (age == null) return Result.other('"$input" is not a number');
  if (age < 0) return Result.other('Age cannot be negative');
  return Result(age);
}

void main() {
  final result = parseAge('42');

  // Exhaustive pattern matching
  final message = switch (result) {
    ValueResult(:final data) => 'Age is $data',
    OtherResult(:final data) => 'Error: $data',
  };
  print(message); // Age is 42

  // Or reduce both cases with fold
  final years = result.fold(value: (age) => age, other: (_) => 0);

  // Quick checks
  print(result.isValue);     // true
  print(result.valueOrNull); // 42
}
```

### 2. Capturing Exceptions

`Result.guard` and `Result.guardAsync` replace repetitive `try`/`catch` blocks. The thrown error is mapped to your error type, and the stack trace is stored on the `OtherResult`:

```dart
Future<Result<User, Failure>> getUser(String id) {
  return Result.guardAsync(
    () => api.fetchUser(id),
    onError: (error, stackTrace) => Failure.network(error, stackTrace: stackTrace),
  );
}

final port = Result.guard(
  () => int.parse(input),
  onError: (error, stackTrace) => 'Invalid port: $input',
);
```

### 3. Chaining & Transforming

```dart
final result = parseAge('42')
    .map((age) => age + 1)                          // transform the value
    .flatMap((age) => age > 150                     // chain another fallible step
        ? Result.other('Unrealistic age')
        : Result(age))
    .mapOther((message) => message.toUpperCase());  // transform the error

final age = result.getOrElse((error) => 0);         // fallback value
final strict = result.getOrThrow();                 // or rethrow the error
```

### 4. Side Effects

```dart
// Both callbacks are required, so every case is handled
result.on(
  value: (age) => print('Age: $age'),
  other: (error) => print('Error: $error'),
);

// All callbacks are optional; `any` fires for both variants
result.when(
  other: (error) => log(error),
  any: (_) => hideLoadingIndicator(),
);
```

### 5. Edge Cases

- **Nullable values**: when `V` is nullable (for example `Result<String?, Failure>`), `valueOrNull` returns `null` for both a `null` value and an `OtherResult`. Use `isValue` or a `switch` to tell them apart.
- **Void results**: use `const Result(null)` for operations that succeed without a value, such as `Result<void, Failure>`.
- **Equality**: two `OtherResult`s with equal data are equal even if their stack traces differ.
- **`getOrThrow` with a `null` error**: throws a `StateError`, because `null` cannot be thrown.

---

## Supporting & Contributing

If you find `bi_result` helpful, here are several ways you can support the project:

### 🌟 Community Support

- **Star the Repository**: Star [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages) on GitHub to help others discover it.
- **Report Issues & Ideas**: Found a bug or need an improvement? Open an issue on [GitHub Issues](https://github.com/ahmedm-gh/dart-packages/issues).
- **Contribute**: Pull requests for optimizations, documentation, or examples are always welcome.
- **Spread the Word**: Recommend `bi_result` in your Flutter/Dart teams, blogs, or communities.

### ☕ Sponsorship & Backing

- **Sponsor on GitHub**: If this package brings value to your commercial apps, consider supporting its maintenance via [GitHub Sponsors](https://github.com/sponsors/ahmedm-gh).
- **Buy Me a Coffee**: Support development with a one-time coffee or recurring donation via [Buy Me a Coffee](https://buymeacoffee.com/ahmeds1).

## Author & Maintainer

Created and maintained by **[AHMED M.](https://github.com/ahmedm-gh)**  

- GitHub: [@ahmedm-gh](https://github.com/ahmedm-gh)
- Repository: [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages)

## License

This package is licensed under the [MIT License](./LICENSE).
