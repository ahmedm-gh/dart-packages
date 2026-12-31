## 1.0.1

- Reformatted package files with `dart format` matching the declared `environment.sdk` lower bound (`>=3.0.0`) to restore `160/160` pub points.
- No functional or API changes.

## 1.0.0

- `EventBox` with type-based routing: listening to `S` receives `S` and all its subtypes, and listening to `Event` receives every event.
- Two ways to listen: `on<S>()` direct handlers that return an `EventBoxSubscription` (about twice as fast as streams), and `events<S>()` broadcast streams.
- Cached dispatch: matching listeners are resolved once per concrete event type, so later emits are a single map lookup. Calling `events<S>()` without listening does not invalidate the cache.
- Synchronous delivery by default; `EventBox(sync: false)` delivers each emit in a microtask, in emit order.
- Sticky events: `emit(event, sticky: true)`, `sticky: true` on `on` and `events`, plus `stickyEvent`, `removeSticky`, and `clearSticky`.
- Interceptors that observe, replace, or drop events: the `interceptors` constructor argument, `addInterceptor`, and `removeInterceptor`.
- Listener error isolation: a throwing handler never stops the others. The error goes to `onError`, or is logged as an `EventBoxListenerError` and forwarded to the zone.
- Stream listeners can emit the event type they are listening to; re-entrant events are queued instead of throwing.
- `destroy()` cancels every handler, closes every stream, clears sticky events and interceptors, and is safe to call from inside a listener, including during nested emits.
- `EventBoxObserver` mixin with `onEventBox` (returns its subscription; supports `onError` and `sticky`), `emitToEventBox`, and `cancelEventBoxListeners`, a debug check against duplicate handlers, and a finalizer that cancels leaked subscriptions.
- Logging through `EventBox.globalLogLevel` (defaults to warnings and errors) and `EventBox.globalLogger`, which receives an `EventBoxLogRecord`. Built-in `EventBoxLoggers.developer` (default), `console`, and `silent`. Each box can override the level, logger, and error mapper.
- Sealed `EventBoxError` hierarchy: `EventBoxClosedError`, `EventBoxListenerError`, `EventBoxDuplicateHandlerError`, and `EventBoxLeakedSubscriptionsError`.
- Error mappers (`EventBox.globalErrorMapper`, or per box) convert reported and thrown errors into your app's own error type; returning `null` keeps the default error.
