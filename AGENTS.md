# Tehreer-Cocoa

The Cocoa repo is [Tehreer-Cocoa](https://github.com/Tehreer/Tehreer-Cocoa) (SwiftPM package `TehreerCocoa`, iOS 12+, Swift 6.2 language mode). `Libraries/TehreerCore` is a git submodule of [Tehreer-Core](https://github.com/Tehreer/Tehreer-Core) and is compiled as a unity build (`Source/Tehreer.c`, `TR_CONFIG_UNITY`, `SB_CONFIG_EXPERIMENTAL_TEXT_API`) by the `Tehreer` target in `Package.swift`. The sibling wrapper is [Tehreer-Android](https://github.com/Tehreer/Tehreer-Android); the two public APIs are kept on par.

## Docs and skills

Read the doc before working in its area; each is loaded only when needed.

- Adding or changing a Swift class, value type or `<Type>+Tehreer.swift` extension over a Core object (handles, lifetimes, laziness, mapping rules): [Documentation/Bridging.md](Documentation/Bridging.md).
- `Typesetter`, text attributes, `TypefaceManager`, `FrameResolver`, glyph buffers, `Renderer`, drawing: [Documentation/TextLayout.md](Documentation/TextLayout.md).
- The views (`TLabel`, `TTextView`, `StyledText`, `ScrollableText`), `ViewAttachment` and the demo app: [Documentation/ViewsDemo.md](Documentation/ViewsDemo.md).
- Skills (`.claude/skills/`): `cocoa-core-sync` when the Core API changed and the wrapper has to follow; `cocoa-android-parity` to compare the public API with Tehreer-Android.

## Principles

1. **Core owns the logic.** Layout, shaping, matching, drawing math, run backgrounds and decorations, cluster/caret math, typeface registry and CSS style matching live in Core. Swift never re-implements them. If Cocoa needs a rule Core lacks, add it to Core (with tests there), then bridge it.
2. **The bridge is thin.** A Swift member converts arguments, calls one `TR*` function, converts the result. No algorithms, no mirrored state, except what Core cannot give (`Documentation/Bridging.md`, "What the wrapper remembers").
3. **Swift keeps Apple/Swift terminology, not Core's.** `CGFloat`, `CGRect`, `UIColor`, `NSAttributedString`, `CGContext`, `Range<Int>`, `String.Index`, `TypefaceTag = Int` / `TypeFamilyID = Int` (Core's integers, no mapping), `drawStyle`, `strokeRadius`. Core words are mirrored when they say something new (`computeInkBox`, `isScalable`, `bitmapStrikes`), not when they are only C idiom (`GetStartIndex/GetEndIndex` → `codeUnitRange`).
4. **API compatibility is not sacred.** Break Swift API when it lets the wrapper follow Core more directly; say so in the summary.
5. **Conversions are lazy.** Never convert Core data into Swift arrays/objects in an initializer. Read from Core when the property is asked for, or build once on first use, thread safely (`Documentation/Bridging.md`, "Nothing is converted until it is asked for").
6. **Apple-only concerns stay in Swift:** `NSAttributedString` ↔ attributes, `CGContext` painting through the draw callbacks, shadows, `TextReplacement`/`ViewAttachment` drawing, UIKit/SwiftUI views (`TLabel`, `TTextView`, `StyledText`, …).
7. **Names follow Core where Core says it better.** `DrawStyle` (not rendering style), `strokeRadius` (not width), ink box, `isScalable`. Keep the same default values as Core (stroke radius 0.5) so no scaling code is needed.
8. **No deprecated API, Swift 6.2 clean.** The build must show no warnings from `Source/` (`xcodebuild … | grep warning: | grep -v Libraries/`). Replace a deprecated call (`String(cString: array)`, `SBScriptGetOpenTypeTag`) instead of silencing it.

## Code style of the wrapper

- **Copyright header.** A newly introduced file says `Copyright (C) 2026 Muhammad Tayyab Akram`. A file that already existed and is touched gets a range from its first year to 2026 (`2019-2026`; a single old year becomes `2019-2026`; a file first written in 2026 stays `2026`). Check with `git status`: new/untracked files have one year, modified files end with `-2026`.
- **Public documentation.** The doc comment of a public declaration describes what a caller can
  observe. It does not mention Core, storage, sharing, caching, laziness or temporary buffers; those
  belong in the guides of `Documentation/` and in the comments of internal code.
- **No dots in file names** besides the extension: `Renderer+Tehreer.swift`, not `Renderer.RenderingStyle+Tehreer.swift`. Put the conversions of nested types in the file of their outer type (`Typeface+Tehreer.swift` has `Weight`, `Width`, `Slope`).
- **Calls break only when they do not fit in 100 columns.** A call that fits stays on one line, however many arguments it has. A call that does not fit uses the modern style: the line ends with the opening parenthesis, every argument has a line of its own (indented 4 more than the line that holds the call), and the closing parenthesis starts a line with the indentation of the call:
  ```swift
  let frame = TRFrameResolverCreateFrame(
      core,
      TRUInteger(codeUnitRange.lowerBound),
      TRUInteger(codeUnitRange.count)
  )
  ```
  Calls with a single argument, declarations, patterns (`case .foo(let a, let b)`), attributes, strings and comments are not rewritten. Nested calls are judged on their own line after the outer one is broken. The check is the line length of the whole line (text before the call, the call joined with `, `, text after it), not the call alone.

## Layout

```
Source/
  Bridging/    one file per EXTENDED type, named <Type>+Tehreer.swift (see `Documentation/Bridging.md`)
  Graphics/    Typeface, FontFile, FontStream, TypefaceManager, TypeFamily, Renderer, GlyphImage, GlyphCache, GlyphLayers,
               VariationAxis, NamedStyle, ColorPalette, BitmapStrike, Type{Weight,Width,Slope}
  Layout/      Typesetter (struct over a storage class), BoundaryType, FrameResolver, ComposedFrame/Line, GlyphRun, TextReplacement, ...
  SFNT/        ShapingEngine, ShapingResult, SFNTTag, Tables/ (Head, Hhea, Maxp, OS2, Post, Name)
  Unicode/     SheenBidi wrappers (Bidi*, Script, CodePoint, BidiClass, GeneralCategory)
  Utilities/   Mutex, Locked, Lazy, CoreBacked
  Views/ SwiftUI/   UI only
Tests/         Swift Testing, uses the fixture fonts of Core (TestFonts.path → Libraries/TehreerCore/Tests/Fonts).
               A test file is in the folder that its source file has in Source/ (Graphics, Layout, SFNT/Tables, ...);
               the helpers that all of them share are at the top
```

Every file that touches `TR*` has `internal import Tehreer` (SheenBidi: `internal import SheenBidi`). Core types must never appear in a public or `@inlinable` signature; keep them in `private`/internal members.

## Build, test and commit

Build (`swift build` fails on macOS: no UIKit):

```bash
xcodebuild build -scheme TehreerCocoa -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch>
```

```bash
xcodebuild test -scheme TehreerCocoa -destination 'platform=iOS Simulator,id=<iPhone sim id>' -derivedDataPath <scratch> > log 2>&1
grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)|Restarting" log
xcodebuild build -project Demo/Demo.xcodeproj -scheme TehreerDemo -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch2> CODE_SIGNING_ALLOWED=NO
```
- Run long jobs in the background with output to a file; keep derived data in a temporary directory and delete it afterwards. A "Restarting after unexpected exit" line means a crash; read the lines before it.
- Never `pkill -f "xcodebuild test"` from a command containing that text (it kills its own shell).
- Tests: `RendererTests`, `TypesetterTests`, `TypesetterTextTests`, `DrawTests` (pixel counts on a bitmap), `TypefaceManagerTests` (unregister in `deinit`; the manager is process-global), `TypefaceTests`, `FontFileTests`, `SFNTTableTests`, `TTextView*Tests` (nested in `ViewTests`), `LazyTextManagerTests` (the SwiftUI `ScrollableText`), `ReplacementManagerTests`. Fixtures are the fonts of Core. Add a test for every bridged capability, next to the neighbouring one.
- Writing tests (Swift Testing, not XCTest):
  - The name is a sentence in backticks: ``@Test func `a link is found under its text`()``. Run one with ``-only-testing:'TehreerCocoaTests/TypefaceTests/`glyph names`()'``; a view suite is `TehreerCocoaTests/ViewTests/TTextViewTests`.
  - The body has the sections `// Given`, `// When` and `// Then`, once each and in this order. `// Given` is left out when there is nothing to set up. A second scenario or a next step is another test, whose `// Given` brings the state about; setup that tests share goes in a private helper. Only a loop over inputs has `// When` and `// Then` inside it.
  - An action is made under `// When` and its result is kept in a constant; `// Then` only checks. A condition that the setup relies on is a `try #require` under `// Given`, not an `#expect`.
  - Suites run in parallel in one process. A suite that touches process-global state is `.serialized`, and a suite that shows a view is nested in `ViewTests`, which is.
  - Wait by suspending (`TTextViewFixture.wait`, `Task.sleep`), never by running a run loop: the test is a job of the main queue, so nothing else that is on the queue would run.
  - Threads that a test makes itself record into a `FailureCounter`; an `#expect` that fails there is not reported for the test.
  - Compare with a tolerance through `expectClose`, and convert literal arithmetic, as in `#expect(line.width == CGFloat(1114.0 + 1149.0))`. The macro takes the arithmetic as `Double`: `==` then fails for equal values, and a call that has it as an argument, `#expect(contains(x, 1.0 + 2.0))`, **checks nothing**.
  - The result of a mutating call is kept first, `let isAppended = text.append("c")`, as the macro cannot make the call by itself.
  - The build of the tests must have no warnings either. "Result of call is unused" in an `#expect` means that it checks nothing.
- Commit only when asked; tag `[lib]`/`[test]`; stage explicit files (not `.build/`).
