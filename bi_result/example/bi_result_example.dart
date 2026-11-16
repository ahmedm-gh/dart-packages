import 'package:bi_result/bi_result.dart';

Result<int, String> parsePort(String input) {
  return Result.guard(
    () => int.parse(input),
    onError: (error, stackTrace) => 'Invalid port: "$input"',
  ).flatMap(
    (port) => port > 0 && port < 65536
        ? Result(port)
        : Result.other('Port out of range: $port'),
  );
}

Future<Result<String, String>> fetchGreeting(String name) {
  return Result.guardAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (name.isEmpty) throw ArgumentError('name must not be empty');
    return 'Hello, $name!';
  }, onError: (error, stackTrace) => 'Greeting failed: $error');
}

Future<void> main() async {
  // 1. Exhaustive pattern matching.
  for (final input in ['8080', 'abc', '70000']) {
    final message = switch (parsePort(input)) {
      ValueResult(:final data) => 'Listening on $data',
      OtherResult(:final data) => data,
    };
    print(message);
  }

  // 2. Reducing to a single value with fold.
  final label = parsePort('443')
      .fold(value: (port) => 'https:$port', other: (error) => 'unavailable');
  print(label);

  // 3. Fallbacks and transformations.
  print(parsePort('oops').getOrElse((_) => 80));
  print(parsePort('3000').map((port) => port + 1));

  // 4. Async exception capture.
  print(await fetchGreeting('Dart'));
  print(await fetchGreeting(''));
}
