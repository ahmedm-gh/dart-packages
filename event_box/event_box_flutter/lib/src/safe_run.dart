import 'package:flutter/scheduler.dart';

/// Whether the framework is building, laying out or painting a frame.
///
/// [EventBox] delivers synchronously, so an event emitted from a `build`
/// method reaches listeners mid-frame, when `setState` and showing UI are not
/// allowed.
bool get inFrame =>
    SchedulerBinding.instance.schedulerPhase ==
    SchedulerPhase.persistentCallbacks;

/// Runs [callback] now, or after the current frame when called mid-frame.
/// [isAlive] is checked before a deferred callback runs.
void runWhenSafe(bool Function() isAlive, void Function() callback) {
  if (inFrame) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (isAlive()) callback();
    });
  } else {
    callback();
  }
}
