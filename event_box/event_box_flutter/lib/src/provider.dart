import 'package:event_box/event_box.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Provides an [EventBox] to its descendants.
///
/// Use [EventBoxProvider.new] to create a box that the provider owns and
/// destroys when it is removed from the tree, or [EventBoxProvider.value] to
/// provide a box you manage yourself.
///
/// Descendants read it with [EventBoxProvider.of] or `context.eventBox`.
class EventBoxProvider extends StatefulWidget {
  /// Creates a provider that owns the box returned by [create].
  ///
  /// [create] is called once, lazily, and the box is destroyed when the
  /// provider is disposed.
  const EventBoxProvider({
    super.key,
    required EventBox Function() create,
    required this.child,
  }) : _create = create,
       _value = null;

  /// Creates a provider for an existing [value], which it never destroys.
  const EventBoxProvider.value({
    super.key,
    required EventBox value,
    required this.child,
  }) : _create = null,
       _value = value;

  final EventBox Function()? _create;
  final EventBox? _value;

  /// The widget below this provider.
  final Widget child;

  /// The [EventBox] from the closest [EventBoxProvider] ancestor.
  ///
  /// With [listen] set to `true` (the default), [context] is rebuilt when the
  /// provided box is replaced. Use `listen: false` in callbacks and in
  /// `initState`.
  ///
  /// Throws a [FlutterError] when there is no provider above [context].
  static EventBox of(BuildContext context, {bool listen = true}) {
    final box = maybeOf(context, listen: listen);
    if (box == null) {
      throw FlutterError.fromParts([
        ErrorSummary('No EventBoxProvider found in context.'),
        ErrorDescription(
          '${context.widget.runtimeType} needs an EventBox, but no '
          'EventBoxProvider is an ancestor of this context.',
        ),
        ErrorHint(
          'Wrap your app (or this subtree) in an EventBoxProvider, or pass '
          'an EventBox to the widget directly through its `box` parameter.',
        ),
        context.describeElement('The context used was'),
      ]);
    }
    return box;
  }

  /// Like [of], but returns `null` when there is no provider above [context].
  static EventBox? maybeOf(BuildContext context, {bool listen = true}) {
    // getElementForInheritedWidgetOfExactType (rather than the newer
    // getInheritedWidgetOfExactType) keeps every supported Flutter version.
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_EventBoxScope>()
        : context
                  .getElementForInheritedWidgetOfExactType<_EventBoxScope>()
                  ?.widget
              as _EventBoxScope?;
    return scope?.box;
  }

  @override
  State<EventBoxProvider> createState() => _EventBoxProviderState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      FlagProperty(
        'ownership',
        value: _create != null,
        ifTrue: 'owns its box',
        ifFalse: 'external box',
      ),
    );
  }
}

class _EventBoxProviderState extends State<EventBoxProvider> {
  EventBox? _owned;

  EventBox get _box => widget._value ?? (_owned ??= widget._create!());

  @override
  void didUpdateWidget(EventBoxProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Switched from an owned box to an external one.
    if (widget._value != null && _owned != null) {
      _owned!.destroy();
      _owned = null;
    }
  }

  @override
  void dispose() {
    _owned?.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _EventBoxScope(box: _box, child: widget.child);
}

class _EventBoxScope extends InheritedWidget {
  const _EventBoxScope({required this.box, required super.child});

  final EventBox box;

  @override
  bool updateShouldNotify(_EventBoxScope oldWidget) =>
      !identical(box, oldWidget.box);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<EventBox>('box', box));
  }
}
