# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.7] - 2026-12-04

### Added

- Added quick-win star indicators (`⭐`) from `bv` between priority and status on
  open issue rows, with tooltip reasons and graceful degradation when `bv` is
  unavailable.

### Changed

- Changed the Ready list view (`r`) to include unblocked in-progress (`PROG`)
  issues alongside ready open issues, matching the `bv` viewer's ready filter.

## [0.1.6] - 2026-11-27

### Fixed

- Fixed byte compilation on Emacs 31 by replacing the obsolete `when-let` macro
  in the blocker analysis view.
- Fixed incremental builds so they load newer source files when bytecode is
  stale.
- Fixed Makefile quoting so package-lint runs when installed, and reworded the
  priority comparator docstring to resolve a Checkdoc warning.

## [0.1.5] - 2026-11-27

### Added

- Added **Why blocked?** to the issue list and detail menus. The analysis view
  links to unresolved blockers and distinguishes ready root blockers from work
  already in progress.

### Changed

- Renamed the issue detail section for dependents from **Unblocks** to
  **Blocks**.

## [0.1.4] - 2026-09-07

### Added

- Added an in-progress list view (`beads-list-in-progress`, alias
  `beads-in-progress`) bound to `i` and `p` in list buffers and to `i` in the
  command menus.
- Added the `beads-version` constant and matching interactive command, and
  included the package version in the `beads-check` report.

### Changed

- Changed the Open list view to show every non-closed issue (in-progress,
  blocked, and deferred included), matching the `bv` viewer's open filter.
- Sorted same-priority list rows by status activity so in-progress issues appear
  above open ones.

## [0.1.3] - 2026-09-06

### Changed

- Changed `M-x beads` and its `M-x bv` alias to initially list only open issues.
- Ignored local `br` WAL certificate and fsqlite migration state files.

### Fixed

- Fixed menu-binding regression tests across older Transient releases and the
  representation bundled with Emacs 31.

## [0.1.2] - 2026-08-18

### Fixed

- Reserved a safety column so end-of-line markers and window dividers do not
  overwrite the final relative-age character in list rows.

## [0.1.1] - 2026-08-18

### Changed

- Renamed the Emacs package, features, modules, commands, customization group,
  variables, and installation directory to `beads`; retained `M-x bv` as a short
  alias for `M-x beads`.

### Fixed

- Fixed narrow list rows so relative creation ages remain visible in
  horizontally split Emacs windows.
- Required `br` and `bv` executable names to resolve through `exec-path` instead
  of accepting absolute or relative paths.
- Made the help popup context-sensitive and kept it aligned with every direct
  binding in list, issue-detail, and analysis buffers.

### Added

- Added responsive issue rows with type icons, compact states, titles, and
  right-aligned relative creation times.
- Added in-place All, Open, Closed, Ready, Blocked, label, and search list
  filters matching the main `bv` filtering keys.
- Added issue ID and title completion to interactive `beads-show` selection.
- Added visual word wrapping to `beads-show` detail buffers.
- Added debounced automatic refresh after external Beads JSONL changes.
- Added the initial Emacs 29+ interface to `br` and `bv`.
- Added asynchronous issue lists, issue details, triage, planning, and mutation
  workflows.
- Added byte-compilation, ERT, Checkdoc, optional package-lint, and Emacs 29/30
  continuous integration.
- Added installation, customization, architecture, and contribution
  documentation.
