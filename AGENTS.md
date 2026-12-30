# Tehreer-Cocoa

[Tehreer-Cocoa](https://github.com/Tehreer/Tehreer-Cocoa) is the Swift wrapper of [Tehreer-Core](https://github.com/Tehreer/Tehreer-Core): the SwiftPM package `TehreerCocoa` for iOS 12 and later, in Swift 6.2 language mode. Its public API is kept on par with [Tehreer-Android](https://github.com/Tehreer/Tehreer-Android).

Core is the git submodule `Libraries/TehreerCore`. The `Tehreer` target of `Package.swift` compiles it as a unity build (`Source/Tehreer.c`, with `TR_CONFIG_UNITY` and `SB_CONFIG_EXPERIMENTAL_TEXT_API`).

## Guides and skills

Read the guide of an area before working in it.

| Area | Guide |
|------|-------|
| Swift types over Core objects: handles, lifetimes, laziness, conversions | [Bridging.md](Documentation/Bridging.md) |
| `Typesetter`, attributes, `TypefaceManager`, `FrameResolver`, glyph buffers, `Renderer`, drawing | [TextLayout.md](Documentation/TextLayout.md) |
| `TLabel`, `TTextView`, `StyledText`, `ScrollableText`, `ViewAttachment`, the demo app | [ViewsDemo.md](Documentation/ViewsDemo.md) |

Two skills are in `.claude/skills/`:

- `cocoa-core-sync`: follow a change of the Core API.
- `cocoa-android-parity`: compare the public API with Tehreer-Android.

## Principles

1. **Core owns the logic.** Layout, shaping, drawing math, run backgrounds, decorations, cluster and caret math, the typeface registry and CSS style matching live in Core. Swift never implements them again. A rule that Core lacks is added to Core, with tests there, and then bridged.
2. **The bridge is thin.** A Swift member converts its arguments, calls one `TR*` function and converts the result. It has no algorithms, and keeps no state except what Core cannot give back ("What the wrapper remembers" in `Bridging.md`).
3. **Conversions are lazy.** An initializer never converts Core data into Swift arrays or objects. A property reads from Core when it is asked for, or builds its value once on first use, thread safely ("Nothing is converted until it is asked for" in `Bridging.md`).
4. **The API speaks Swift.** It uses `CGFloat`, `CGRect`, `UIColor`, `NSAttributedString`, `CGContext`, `Range<Int>` and `String.Index`. The identifiers `TypefaceTag` and `TypeFamilyID` are the integers of Core, as `Int`.
5. **Names follow Core where they say more**, as in `DrawStyle`, `strokeRadius`, `computeInkBox`, `isScalable` and `bitmapStrikes`, but not where they are only C idiom: `GetStartIndex` and `GetEndIndex` become `codeUnitRange`. Default values are those of Core, so that nothing has to be scaled.
6. **Apple-only concerns stay in Swift**: the conversion of `NSAttributedString`, painting on a `CGContext` through the draw callbacks, shadows, the drawing of `TextReplacement` and `ViewAttachment`, and the UIKit and SwiftUI views.
7. **API compatibility is not sacred.** Break the Swift API when it lets the wrapper follow Core more directly, and say so in the summary.
8. **No warnings, no deprecated API.** `Source/` and `Tests/` build without warnings. A deprecated call is replaced, not silenced.

## Layout

```
Source/
  Bridging/    conversions between C and Swift, one <Type>+Tehreer.swift for each extended type
  Graphics/    typefaces, font files, the typeface manager, the renderer, the glyph cache
  Layout/      the typesetter, attributes, frames, lines, glyph runs, replacements
  SFNT/        the shaping engine and its result, tags, font features
  Unicode/     wrappers of SheenBidi: bidi, scripts, character properties
  Utilities/   locks, lazy values, helpers of ranges and strings
  Views/       UIKit views
  SwiftUI/     SwiftUI views
Tests/         the folders of Source/, with the shared helpers at the top
Demo/          the demo app
```

- A file that touches `TR*` has `internal import Tehreer`, and one that touches SheenBidi has `internal import SheenBidi`. A Core type never appears in a public or `@inlinable` signature.
- File names have no dot besides the extension: `Renderer+Tehreer.swift`. The conversions of nested types go in the file of their outer type, so `Typeface+Tehreer.swift` has `Weight`, `Width` and `Slope`.

## Code style

- **Copyright header.** A new file says `Copyright (C) <current year> Muhammad Tayyab Akram`. When an older file is touched, its header becomes the range from its first year to the current one, `<first year>-<current year>`.
- **Public documentation** describes what a caller can observe. It does not mention Core, storage, sharing, caching, laziness or temporary buffers, which belong in the guides and in the comments of internal code.
- **Calls break only when their line does not fit in 100 columns.** A call that fits stays on one line, however many arguments it has. Otherwise every argument gets a line of its own:
  ```swift
  let frame = TRFrameResolverCreateFrame(
      core,
      TRUInteger(codeUnitRange.lowerBound),
      TRUInteger(codeUnitRange.count)
  )
  ```
  Nested calls are judged again after the outer one is broken. Calls with a single argument, declarations, patterns, attributes, strings and comments are left as they are.

## Build, test and commit

`swift build` fails on macOS, which has no UIKit. Use `xcodebuild`, with the derived data in a temporary directory that is deleted afterwards.

Build the library:

```bash
xcodebuild build -scheme TehreerCocoa -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch> > build.log 2>&1
grep warning: build.log | grep -v Libraries/
```

Run the tests:

```bash
xcodebuild test -scheme TehreerCocoa -destination 'platform=iOS Simulator,id=<iPhone sim id>' -derivedDataPath <scratch> > test.log 2>&1
grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)|Restarting" test.log
```

Build the demo:

```bash
xcodebuild build -project Demo/Demo.xcodeproj -scheme TehreerDemo -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch2> CODE_SIGNING_ALLOWED=NO
```

- Run long jobs in the background, with their output in a file.
- Run one test with ``-only-testing:'TehreerCocoaTests/TypefaceTests/`glyph names`()'``, and a view suite with `-only-testing:TehreerCocoaTests/ViewTests/TTextViewTests`.
- "Restarting after unexpected exit" means a crash. Read the lines before it.
- Never run `pkill -f "xcodebuild test"` from a command that contains that text, as it kills its own shell.

### Writing tests

Every bridged capability has a test, next to the neighbouring one. The tests use Swift Testing, not XCTest, and the fixture fonts of Core (`TestFonts.path`).

- **Name.** A sentence in backticks: ``@Test func `a link is found under its text`()``.
- **Structure.** `// Given`, `// When` and `// Then`, once each and in this order.
  - `// Given` is left out when there is nothing to set up. A condition that it relies on is a `try #require`.
  - `// When` makes the action and keeps its result in a constant. `// Then` only checks. For a mutating call this is a must, as `#expect` cannot make it: `let isAppended = text.append("c")`.
  - A second scenario is another test, and shared setup goes in a private helper. Only a loop over inputs has `// When` and `// Then` inside it.
- **Shared state.** Suites run in parallel in one process. A suite that touches process-global state is `.serialized`, one that shows a view is nested in `ViewTests`, and one that registers typefaces unregisters them in `deinit`.
- **Waiting.** Suspend with `TTextViewFixture.wait` or `Task.sleep`. Never run a run loop: the test is a job of the main queue, so nothing else on the queue would run.
- **Threads.** A thread that a test makes records into a `FailureCounter`, as an `#expect` that fails there is not reported.
- **Checks that check nothing.** These mistakes compile:
  - Literal arithmetic is taken as `Double`. Convert it, as in `#expect(line.width == CGFloat(1114.0 + 1149.0))`: without that, `==` fails for equal values, and a call such as `#expect(contains(x, 1.0 + 2.0))` checks nothing.
  - "Result of call is unused" in an `#expect` means that it checks nothing.
- **Tolerance.** Compare with one through `expectClose`.

### Commits

- Commit only when asked, and stage explicit files.
- Prefix the subject with `[lib]`, `[test]`, `[demo]` or `[ci]` only when every file of the commit is in that area. Any other commit has no prefix.
