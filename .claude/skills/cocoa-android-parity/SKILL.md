---
name: cocoa-android-parity
description: Keep the public API of Tehreer-Cocoa on par with Tehreer-Android. Use when verifying the Swift API against the Kotlin one after a change, adding a public type or member, or deciding whether a difference from Android is deliberate. Needs the Tehreer-Android repository checked out next to this one.
---

# Parity with Android

Public API stays on par with [`Tehreer-Android`](https://github.com/Tehreer/Tehreer-Android) (`tehreer-android/src/main/java/com/mta/tehreer`), in Swift terms: Typeface (+tables, bitmap strikes, glyph names, variants), FontFile, TypefaceManager/TypeFamily, Renderer, GlyphCache, ShapingEngine/Result, Typesetter, FrameResolver, ComposedFrame/Line, GlyphRun, BidiAlgorithm/Paragraph/Line/Run/Pair, ScriptClassifier/Run, CodePoint/BidiClass/GeneralCategory/Script, SFNT tables (Head, Hhea, Maxp, OS/2, Post, Name), widgets. To check after a change, list the public members of the Kotlin class and compare with the Swift one. Differences that are deliberate: `Typesetter` is one copy-on-write struct, where Android has `Typesetter` and `MutableTypesetter` classes; `ShapingResult` is an immutable `Equatable` struct and `GlyphRun`, `ComposedLine`, `ComposedFrame`, `BidiParagraph`, `BidiLine` and `GlyphImage` immutable structs, where Android has classes; `Spanned` spans vs `NSAttributedString` keys; `Script.openTypeTag` is not offered because `SBScriptGetOpenTypeTag` is deprecated (`Script.unicodeTag` instead); `Name` record locales are known only for Windows records.
