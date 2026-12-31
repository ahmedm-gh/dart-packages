# Agent Guidelines: Dart Packages Repository

This repository is a monorepo for high-performance, idiomatic, zero-dependency Dart packages maintained by **AHMED M.** ([@ahmedm-gh](https://github.com/ahmedm-gh)).

Every package in this workspace (`caster`, `tristate`, `cloneable`, etc.) must adhere to the standard publishing rules, code quality conventions, and documentation templates defined below to achieve and maintain **160/160 Pub Points** on [pub.dev](https://pub.dev).

---

## 1. Pub.dev Scoring Rubric: Achieving 160/160 Points

Pana (the Package Analyzer tool) scores packages out of **160 points** across 5 distinct categories:

| Category | Points | Sub-Criteria & Point Breakdown |
| --- | :---: | --- |
| **1. Follow Dart file conventions** | **30 pts** | • `pubspec.yaml` valid, description 60–180 chars, secure `https` URLs (**10 pts**)<br>• OSI-approved open source `LICENSE` (**10 pts**)<br>• Root `README.md` present & non-empty (**5 pts**)<br>• Root `CHANGELOG.md` with current version section (**5 pts**) |
| **2. Provide documentation** | **20 pts** | • 20%+ public API documented with doc comments `///` (**10 pts**)<br>• Runnable code example in `example/` directory (**10 pts**) |
| **3. Support multiple platforms** | **20 pts** | • Support all 6 platforms (Android, iOS, Web, Windows, macOS, Linux) without unconditional `dart:io` (**20 pts**)<br>• WebAssembly (WASM) runtime compatibility |
| **4. Pass static analysis** | **50 pts** | • 0 compilation or analyzer errors (**30 pts**)<br>• 0 analyzer warnings, 0 linter violations, and 100% formatted via `dart format` (**20 pts**) |
| **5. Support up-to-date dependencies** | **40 pts** | • Supports modern/current stable Dart SDK constraint (**20 pts**)<br>• Up-to-date direct and transitive dependencies with valid semver bounds (**20 pts**) |
| **Total Maximum Score** | **160 pts** | **160 / 160 Guaranteed Quality Standard** |

---

## 2. Standard Rules for Publishing Packages on pub.dev

### 2.1. `pubspec.yaml` Specification

Every package must have a valid, fully configured `pubspec.yaml` containing:

```yaml
name: <package_name>
description: A concise, compelling summary between 60 and 180 characters describing the package's primary value.
version: 1.0.0
repository: https://github.com/ahmedm-gh/dart-packages/tree/main/<package_name>
issue_tracker: https://github.com/ahmedm-gh/dart-packages/issues
documentation: https://github.com/ahmedm-gh/dart-packages/tree/main/<package_name>

funding:
  - https://github.com/sponsors/ahmedm-gh
  - https://buymeacoffee.com/ahmeds1

topics:
  - primary-topic
  - secondary-topic
  - utilities

environment:
  sdk: '>=3.0.0 <4.0.0'

dev_dependencies:
  lints: ^6.0.0
  test: ^1.25.6
```

#### Key Requirements

- **`name`**: Lowercase with underscores (`[a-z0-9_]`).
- **`description`**: Must be between **60 and 180 characters** without trailing punctuation or generic filler.
- **`version`**: Follow strict semantic versioning (`MAJOR.MINOR.PATCH`).
- **`repository`**: Point directly to the package's subdirectory within the monorepo (`https://github.com/ahmedm-gh/dart-packages/tree/main/<package_name>`).
- **`issue_tracker`**: Point to `https://github.com/ahmedm-gh/dart-packages/issues`.
- **`documentation`**: Point directly to the package's GitHub repository or subdirectory within the monorepo (`https://github.com/ahmedm-gh/dart-packages/tree/main/<package_name>`).
- **`funding`**: Must be a list containing the maintainer's funding URLs (`https://github.com/sponsors/ahmedm-gh` and `https://buymeacoffee.com/ahmeds1`) for all packages, including those inside group folders.
- **`topics`**: Provide 1 to 5 relevant topics (lowercase alphanumeric with hyphens) for search discovery on pub.dev.
- **`environment.sdk`**: Explicitly specify the supported Dart SDK range.

#### Package Groups (Related Packages)

Related packages (e.g., a core package and its Flutter, generator, DevTools, or example companions) live side by side in a **group folder** named after the core package:

```
<group>/                      # Plain folder: NO pubspec.yaml, README, LICENSE, or config files
├── <group>/                  # The core package (e.g. event_box/event_box)
└── <group>_<companion>/      # Companion packages (e.g. event_box/event_box_flutter)
```

- **Never nest a package inside another package** (no `<package>/packages/...`). Pub applies a parent package's `.pubignore`/`.gitignore` to everything below it, and the parent's analyzer and archive pick up the nested package.
- **Never add a `pubspec.yaml` to a group folder** (no pub workspace roots). Each package is fully self-contained, with its own `analysis_options.yaml`, `.gitignore`, `LICENSE`, `README.md`, and `CHANGELOG.md`.
- **Dependencies between packages are declared in `pubspec.yaml` with real version constraints** (e.g. `event_box: ^1.0.0`), exactly as users will consume them.
- **Local development** against an unpublished or unreleased sibling uses a committed `pubspec_overrides.yaml` with a `path:` override (e.g. `path: ../event_box`). Exclude it from the archive via `.pubignore`, and delete the override once the sibling version is published.
- Standalone packages with no companions stay at the repository root (e.g. `caster/`, `tristate/`).
- **Moving a package changes its GitHub URL.** pub.dev keeps the `repository` and `documentation` URLs of the latest published version until a new version is published, and GitHub does not redirect `tree/main/...` paths. Pana verifies that the `repository` URL contains a matching `pubspec.yaml`. So after moving or renaming a published package's folder, publish a patch release (no code changes needed) with the updated URLs.

For packages inside a group folder:

- **`repository`**: Point directly to the package folder:
  `https://github.com/ahmedm-gh/dart-packages/tree/main/<group>/<package_name>`
- **`documentation`**: Point directly to the package folder on GitHub:
  `https://github.com/ahmedm-gh/dart-packages/tree/main/<group>/<package_name>`
- **`funding`**: Must include the maintainer's funding URLs:

  ```yaml
  funding:
    - https://github.com/sponsors/ahmedm-gh
    - https://buymeacoffee.com/ahmeds1
  ```

- **`issue_tracker`**: Point to `https://github.com/ahmedm-gh/dart-packages/issues`.

---

### 2.2. Directory Layout Convention

Pub enforces strict layout conventions. Deviations produce warnings that prevent automated scoring:

```
<package_name>/
├── .gitignore              # Ignores .dart_tool/, pubspec.lock, *.exe, etc.
├── .pubignore              # Keeps tests, docs, benchmarks, tooling out of the pub.dev archive (see 2.2.1)
├── analysis_options.yaml   # Includes package:lints/recommended.yaml
├── CHANGELOG.md            # Detailed release notes matching pubspec.yaml version
├── LICENSE                 # OSI-approved MIT License
├── pubspec.yaml            # Complete package metadata
├── README.md               # Standardized documentation (see Section 3)
├── lib/
│   ├── <package_name>.dart # Public barrel export file
│   └── src/                # Private implementation files
├── example/
│   └── <package_name>_example.dart  # Runnable example (powers the pub.dev Example tab)
├── doc/                    # MUST BE SINGULAR 'doc', NEVER 'docs' (plural triggers pub warning)
│   └── *.md                # Architecture/audit notes
├── benchmark/              # Official benchmarks (optional; clean of scratch files & binaries)
└── test/
    └── <package_name>_test.dart     # Comprehensive test suite
```

> [!IMPORTANT]
> **Never use `docs/` (plural)**. The official Dart Pub layout requires the documentation directory to be named **`doc/` (singular)**. Plural directory names trigger an immediate publication warning during `dart pub publish --dry-run`.

#### 2.2.1. `.pubignore`: Publish Only What Users Need

Every publishable package must have a `.pubignore` so the archive contains only `lib/`, `example/`, `README.md`, `CHANGELOG.md`, `LICENSE`, `pubspec.yaml`, and `analysis_options.yaml`, plus anything the package declares and needs at use time (for example `bin/` for `executables`, `build.yaml` for builders, or `extension/devtools/build/` for DevTools extensions).

> [!IMPORTANT]
> **A `.pubignore` replaces `.gitignore` for its directory.** Pub then ignores the `.gitignore`, so the `.gitignore` patterns (`.dart_tool/`, `pubspec.lock`, `build/`, and so on) must be repeated in the `.pubignore`.

Standard template (pure Dart packages):

```gitignore
# Excluded from the pub.dev package archive. Users only need lib/, example/,
# README.md, CHANGELOG.md, LICENSE, and pubspec.yaml (plus any executables or
# builder config the package declares).
#
# A .pubignore replaces .gitignore for this directory, so the .gitignore
# patterns are repeated below.

# Development-only content
test/
benchmark/
tool/
doc/

# Local development overrides
pubspec_overrides.yaml

# Build and tool artifacts
.dart_tool/
build/
coverage/
pubspec.lock
*.exe
*.log

# IDE and OS files
.idea/
.vscode/
*.iml
.DS_Store
Thumbs.db
```

- **Flutter packages**: also add `.flutter-plugins-dependencies`. The `test/` and `pubspec_overrides.yaml` patterns match at any depth, so they also cover an example app's `example/test/` and `example/pubspec_overrides.yaml`.
- **Never exclude `example/`.** It powers the pub.dev Example tab and is worth 10 pana points.
- **Excluding `doc/` is safe for README images and links.** pub.dev resolves relative links in `README.md` (for example `doc/diagram.svg`) against the `repository` URL on GitHub. Absolute GitHub links must point to the package's real path (`<group>/<package_name>/...` for grouped packages).
- **DevTools extensions**: keep `extension/devtools/build/` (use `/build/` plus `!extension/devtools/build/**`), but exclude its `*.js.symbols` debug files, which are never loaded at runtime.
- **Verify** with `dart pub publish --dry-run` (or `flutter pub publish --dry-run`). Read the file tree it prints and confirm that nothing from the list above is missing and nothing development-only is included.

---

### 2.3. Multi-Platform & Web/WASM Readiness

For zero-dependency packages in this repository:

- Keep implementations pure Dart so they automatically score **20/20 platform points** across all 6 targets: Android, iOS, Windows, macOS, Linux, and Web (including WebAssembly / WASM).
- Never import `dart:io` unconditionally in libraries intended to support web/WASM environments. Use `dart:developer` or conditional exports when system features are needed.

#### 2.3.1. Flutter Packages

Flutter companion packages (e.g. `event_box_flutter`) must be as independent and widely compatible as possible:

- **Either the widgets layer or `material_ui`, nothing else.** **Never import `package:flutter/material.dart`** (deprecated since Flutter 3.47).
  - **Default: widgets layer only.** Import only `package:flutter/widgets.dart`, `foundation.dart`, `scheduler.dart`, and other non-design-system libraries, so the package works with any design system (e.g. `event_box_flutter`).
  - **Only when Material UI is genuinely required** (e.g. a DevTools extension that must match the DevTools look, like `dependency_box_devtools`): use `package:material_ui/material_ui.dart` (the official Material library) and nothing from `package:flutter/material.dart`. This requires Dart `^3.13.0` and Flutter `>=3.47.0`.
- **Example and tests follow the same choice.** For a widgets-only package, the `example/` app uses `WidgetsApp` and plain widgets (`GestureDetector`, `DecoratedBox`, `Overlay`, ...), and tests import only `widgets.dart`/`foundation.dart`. For a `material_ui` package, they use `material_ui` too.
- **Lowest workable constraints** (widgets-only packages). Set `environment.sdk` and `environment.flutter` to the oldest versions the code really needs (for example `>=3.0.0` / `>=3.10.0` when the core package needs Dart 3). The analyzer then enforces that language version, so newer syntax (dot shorthands from Dart 3.10, `_` wildcard parameters from Dart 3.7, null-aware elements from Dart 3.8) is reported as an error and must not be used. Prefer long-established Flutter APIs (for example `getElementForInheritedWidgetOfExactType` over the newer `getInheritedWidgetOfExactType`).
- **Lints:** `include: package:flutter_lints/flutter.yaml` with `flutter_lints` as a dev dependency.
- **DevTools friendly:** public widgets (and states holding meaningful values) override `debugFillProperties`, so the Widget Inspector shows their configuration.
- **Formatting** uses plain `dart format .` (without `--language-version=latest`). `pana` runs `dart format --output=none --set-exit-if-changed` using the package's `environment.sdk` lower bound (short style for `<3.7`, tall style for `>=3.7`); using `--language-version=latest` on a package with a `<3.7` floor loses 10 points.

---

### 2.4. Code Quality & Verification Gates

Before declaring any package ready or publishing, the following verification pipeline **must pass with zero errors**:

1. **Static Analysis**:

   ```bash
   dart analyze
   ```

   *Requirement*: 0 errors, 0 warnings, 0 lints.
2. **Code Formatting**:

   ```bash
   dart format .
   dart format --output=none --set-exit-if-changed .
   ```

   *Requirement*: 100% formatted matching the package's `environment.sdk` lower bound (do **not** pass `--language-version=latest`; `pana` enforces the style for the package's declared SDK floor).
3. **Automated Tests**:

   ```bash
   dart test
   ```

   *Requirement*: 100% pass rate. Every feature and edge-case bug must have a dedicated test.
4. **Dry-Run Validation**:

   ```bash
   dart pub publish --dry-run
   ```

   *Requirement*: **Package has 0 warnings**.
5. **Local Pana Inspection** (optional local verification):

   ```bash
   dart pub global activate pana
   pana .
   ```

   *Requirement*: **160 / 160 points**.
6. **No Compiled Binaries or Scratch Files**:
   - Ensure `*.exe` is added to `.gitignore`.
   - Delete temporary scratch benchmarks or debugging scripts before publishing.
   - Archive size should be minimal (typically under 50 KB).

---

### 2.5. Markdown & Documentation Conventions (No LaTeX)

> [!IMPORTANT]
> **Never use LaTeX math notation (`$...$` or `$$...$$`)** in `README.md`, `CHANGELOG.md`, or `doc/*.md` files. Pub.dev, GitHub markdown previews, and IDE readers do not render LaTeX math reliably, leaving raw dollar signs and unrendered TeX commands (`$O(1)$`, `$\to$`, `$\le$`) visible to users.
>
> - **Use inline backtick code** for asymptotic complexities, formulas, or code entities: e.g., `O(1)`, `O(n)`, `O(log n)`, `O(d)`.
> - **Use standard Unicode symbols** for arrows, comparisons, and math operators: e.g., `→` (instead of `\to`), `≥` (instead of `\ge`), `≤` (instead of `\le`), `×` (instead of `\times`), `≠` (instead of `\ne`).

---

## 3. Standard `README.md` Template

Every package's `README.md` must adhere to the following visual hierarchy and structure. Replace placeholders like `<package_name>`, `<package_title>`, and `<package_description>` with package-specific data:

> [!TIP]
> **GitHub Stars Badge**: Each package's `README.md` must include a GitHub star badge referencing the monorepo `https://github.com/ahmedm-gh/dart-packages`:
>
> - **Markdown format**:
>   `[![Star on GitHub](https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github)](https://github.com/ahmedm-gh/dart-packages)`
> - **HTML format**:
>   `<a href="https://github.com/ahmedm-gh/dart-packages"><img src="https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github" alt="Star on GitHub"></a>`

```markdown
# <package_name>

[![pub package](https://img.shields.io/pub/v/<package_name>.svg)](https://pub.dev/packages/<package_name>)
[![Star on GitHub](https://img.shields.io/badge/Star_on_GitHub-★-deeppink?style=flat&logo=github)](https://github.com/ahmedm-gh/dart-packages)
[![GitHub](https://img.shields.io/badge/GitHub-ahmedm--gh-blue?logo=github)](https://github.com/ahmedm-gh)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-pink?logo=github)](https://github.com/sponsors/ahmedm-gh)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg)](https://opensource.org/licenses/MIT)

<A compelling, clear 1-2 sentence overview of what the package does and its primary value proposition.>

---

## Features

- **Feature 1**: Description.
- **Feature 2**: Description.
- **Zero Dependencies**: Pure Dart with no third-party runtime dependencies.
- **Blazing Fast**: Optimized for minimal latency and zero unnecessary allocations.

---

## Getting Started

### Installation

Add `<package_name>` to your `pubspec.yaml`:

```yaml
dependencies:
  <package_name>: ^<version>
```

Or run:

```bash
dart pub add <package_name>
# or for Flutter
flutter pub add <package_name>
```

### Import

```dart
import 'package:<package_name>/<package_name>.dart';
```

---

## Usage

### 1. Basic Usage

```dart
import 'package:<package_name>/<package_name>.dart';

void main() {
  // Clear, copy-pasteable example
}
```

### 2. Advanced Usage & Edge Cases

```dart
// Demonstrating specialized patterns, extensions, or error handling
```

---

## Supporting & Contributing

If you find `<package_name>` helpful, here are several ways you can support the project:

### 🌟 Community Support

- **Star the Repository**: Star [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages) on GitHub to help others discover it.
- **Report Issues & Ideas**: Found a bug or need an improvement? Open an issue on [GitHub Issues](https://github.com/ahmedm-gh/dart-packages/issues).
- **Contribute**: Pull requests for optimizations, documentation, or examples are always welcome.
- **Spread the Word**: Recommend `<package_name>` in your Flutter/Dart teams, blogs, or communities.

### ☕ Sponsorship & Backing

- **Sponsor on GitHub**: If this package brings value to your commercial apps, consider supporting its maintenance via [GitHub Sponsors](https://github.com/sponsors/ahmedm-gh).
- **Buy Me a Coffee**: Support development with a one-time coffee or recurring donation via [Buy Me a Coffee](https://buymeacoffee.com/ahmeds1).

## Author & Maintainer

Created and maintained by **[AHMED M.](https://github.com/ahmedm-gh)**  

- GitHub: [@ahmedm-gh](https://github.com/ahmedm-gh)
- Repository: [ahmedm-gh/dart-packages](https://github.com/ahmedm-gh/dart-packages)

## License

This package is licensed under the [MIT License](./LICENSE).

```

---

## 4. Checklist for AI Agents Working on Any Package

Before completing a task or submitting changes for a package:

- [ ] `pubspec.yaml` has `name`, `description`, `version`, `repository`, `issue_tracker`, `documentation`, `funding`, and `topics`.
- [ ] Packages inside a group folder (`<group>/<package_name>`) have `repository` and `documentation` pointing to that folder, and the group folder itself contains no `pubspec.yaml` or package files.
- [ ] No package is nested inside another package; cross-package dependencies use version constraints in `pubspec.yaml`, with local `path:` overrides only in `pubspec_overrides.yaml`.
- [ ] Flutter packages import either only the widgets layer or `package:material_ui`, and never `package:flutter/material.dart` (Section 2.3.1).
- [ ] `.pubignore` follows the standard template (Section 2.2.1), and the `--dry-run` file tree contains only what users need.
- [ ] If the package folder was moved or renamed, a patch release is planned so the `repository`/`documentation` URLs on pub.dev point to the new path.
- [ ] Documentation directory is named `doc/` (never `docs/`).
- [ ] `example/<package_name>_example.dart` exists, compiles, and runs cleanly.
- [ ] `README.md` includes the 5 standard badges (pub package, Star on GitHub, GitHub profile, Sponsor, License), installation, usage, supporting & contributing, author & maintainer, and license sections.
- [ ] `CHANGELOG.md` documents the changes for the version specified in `pubspec.yaml`.
- [ ] `LICENSE` is present with the current year and author name (`AHMED M.`).
- [ ] `dart analyze` reports **0 issues**.
- [ ] `dart format` reports **0 files changed** (run `dart format .`, without `--language-version=latest`).
- [ ] `dart test` passes **100% of tests**.
- [ ] `dart pub publish --dry-run` reports **0 warnings**.
- [ ] No LaTeX math syntax (`$...$`) is used in any markdown documentation; use inline code (e.g. `O(1)`) and Unicode symbols (`→`, `×`) instead.
- [ ] Package achieves or maintains **160/160 pub points** under `pana`.
