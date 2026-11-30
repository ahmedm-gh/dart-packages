## 1.0.2

- Migrated from the deprecated `package:flutter/material.dart` to `package:material_ui/material_ui.dart` (the official Material UI library), which removes the deprecation diagnostics reported on Flutter 3.47+.
- Requires Dart 3.13+ and Flutter 3.47+ (the minimum supported by `material_ui`).
- Rebuilt the DevTools extension bundle; the extension now reports version 1.0.2 in DevTools.
- No functional changes.

## 1.0.1

- Updated the `repository` and `documentation` links to the package's new location in the monorepo (`dependency_box/dependency_box_devtools`).
- Smaller package archive: the web renderer's debug symbol files (`*.js.symbols`) are no longer published.
- No code changes.

## 1.0.0

- Initial release of the official Flutter DevTools extension for `dependency_box`.
- Interactive inspection of registrations, lifetime strategies, and instance heap allocation status.
- Scope hierarchy tree visualization and parent-child navigation.
- Dependency graph viewer with interactive zoom/pan controls.
- Health diagnostics and warnings for shadowed registrations and disposed scopes.
- Zero-overhead architecture with on-demand snapshot model and weak reference tracking.

