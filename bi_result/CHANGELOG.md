## 1.0.1

- Slimmer package archive: tests, documentation sources, and local tooling are no longer published (new `.pubignore`).
- No code changes.

## 1.0.0

- Initial release, extracted from an internal `core` utilities package.
- Sealed `Result<V, O>` with `ValueResult` and `OtherResult` variants, supporting exhaustive `switch` pattern matching.
- `when`, `on`, `fold`, `map`, `mapOther`, `mapBoth`, `flatMap`, `flatMapOther`, `flatMapBoth`, `getOrElse`, `isValue`, `isOther`, `valueOrNull`, and `otherOrNull`.
- `Result.guard` and `Result.guardAsync` to capture thrown exceptions as an `OtherResult` with their stack trace.
- `getOrThrow` to unwrap a value or rethrow the alternative with its original stack trace.
- Value equality and `hashCode` for both variants (the stack trace does not take part in equality).
