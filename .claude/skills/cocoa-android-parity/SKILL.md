---
name: cocoa-android-parity
description: Keep the public API of Tehreer-Cocoa on par with Tehreer-Android. Use when verifying the Swift API against the Kotlin one after a change, adding a public type or member, or deciding whether a difference from Android is deliberate. Needs a checkout of the Tehreer-Android repository.
---

# Parity with Android

Public API stays on par with [`Tehreer-Android`](https://github.com/Tehreer/Tehreer-Android) (`tehreer-android/src/main/java/com/mta/tehreer`, branch `main`), in Swift terms: Typeface (+tables, bitmap strikes, glyph names, variants), FontFile, TypefaceManager/TypeFamily, Renderer, GlyphCache/GlyphImage, ShapingEngine/Result, Typesetter, FrameResolver, ComposedFrame/Line, GlyphRun, BidiAlgorithm/Paragraph/Line/Run/Pair, ScriptClassifier/Run, CodePoint/BidiClass/GeneralCategory/Script, widgets and Compose functions (UIKit and SwiftUI views here).

To check after a change:

1. Put both wrappers on the same Core (`cocoa-core-sync`), or the difference may be Core's.
2. Go through the commits of Android since the last pass, and decide for each whether the same defect or gap is here, by reading or testing the Swift code. Commits about Kotlin, JNI, Gradle or R8 have nothing to port.
3. List the public members of the Kotlin class and compare them with the Swift ones, then compare behaviour: defaults, failure cases, what counts as equal.
4. The Android side has the same list in `.claude/skills/android-cocoa-parity/SKILL.md`. Either list can be out of date, so check the code before relying on an entry.

## Differences that are deliberate

- `Typesetter` is one copy-on-write struct, where Android has `Typesetter` and `MutableTypesetter` classes.
- `NSAttributedString` stands where Android has `Spanned`. `Typesetter(text:)` and `attributedString` only convert, so no source string is kept. Android also has attributes of its own for spans (clickable spans, leading margins, line backgrounds).
- `ShapingResult`, `GlyphRun`, `ComposedLine` and `ComposedFrame` are immutable `Equatable` structs, equal by content, where Android compares them by identity. `BidiParagraph`, `BidiLine` and `GlyphImage` are immutable structs without `==`.
- `BidiRun`, `BidiPair` and `ScriptRun` have a generated `Hashable`, as the data classes of Android have their `equals`, but no public initializer. The equality of the two runs includes their `substring`, so runs of different texts differ.
- `substring` exists only here, on everything that has a `codeUnitRange` (`BidiParagraph`, `BidiLine`, `BidiRun`, `ScriptRun`, `ShapingResult`, `GlyphRun`, `ComposedLine`, `ComposedFrame`). It is how Swift code gets text and `String.Index` values from a result; on Android the caller cuts the string by the UTF-16 range. `Range(codeUnitsOf:in:)` exists only here too, for the way back; every other member takes and gives UTF-16 code units, as on Android.
- What Android throws for is `nil`, `false` or `0` here when the caller can expect it, and a failed precondition when it is a mistake. `Typeface.variationInstance(forCoordinates:)` and `colorInstance(forColors:)` return `nil` for a typeface without axes or palettes, and fail a precondition for a wrong count. `TypefaceManager.tag(of:)` and `familyID(of:)` return `0` for a typeface that is not registered.
- The SFNT tables (`HeadTable`, `HheaTable`, `MaxpTable`, `OS2Table`, `PostTable`, `NameTable`) are only here; Android gives the bytes of a table. The locale of a name record is known only for Windows records.
- Coordinates and colors are `[CGFloat]` and `[UIColor]`, where Android has `FloatArray` and `IntArray`.
- Font features are dictionaries of tags, where Android has a `FontFeature` type.
- `TextReplacement` declares a `leading`, which nothing reads; Android has none.
- Methods that make an object are named `make…`, as Swift names them, where Android has `create…`.
- `Script.openTypeTag` is not offered, because `SBScriptGetOpenTypeTag` is deprecated (`Script.unicodeTag` instead).
- The SwiftUI views use modifiers, callbacks and a reader proxy, where the Compose functions use state objects that the caller holds. `StyledText` has highlights here only.
- `StyledText` is as large as its text, as `Text` of SwiftUI is, so it has no room to align the text in except for the rounding of its size.
- A view of a `ViewAttachment` stays attached while the text view is out of the window. The attachment refers to it weakly, so nothing is kept alive by the text.

## Decisions that hold in both wrappers

- Core owns the logic; a wrapper does not work around Core.
- A text is read and edited through `Attribute`, one case per Core attribute, and default attributes are a list of them. There is no editing by spans or by attributed strings.
- The slant is `obliqueness`, positive leans right. There is no skew property.
- Custom attributes of a client are not supported. The wrapper registers its link, so that glyph runs split at link boundaries and report it. No new link API on the text views.
- `LineLocator` is internal, until the caret system decides which line queries to expose.
- Content that takes the place of text is a `TextReplacement`; the one that shows a view is a `ViewAttachment`. Each text view that shows an attachment has a view of its own for it.
- The rects of a selection are one for each line, and one for each separate piece of a line when the range crosses a change of direction. Glyph runs that touch are one piece.
- The bitmap or layer of a glyph image counts in the size of the glyph cache.
