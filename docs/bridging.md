# Bridging Core objects into Swift

Read this before adding or changing a Swift wrapper class, value type or `<Type>+Tehreer.swift` extension over `TR*` functions. Repo rules are in `AGENTS.md`; text, layout and drawing wrappers are in [text-layout.md](text-layout.md).

## Bridging extensions (`<Type>+Tehreer.swift`)

Conversions between a Core value type and a Swift/Foundation/CG/UIKit type live in **one extension file per extended type**, in `Source/Bridging/`, named after the extended type:

| File | Content |
|------|---------|
| `String+Tehreer` | `init(_ view: UnsafePointer<TRStringView>?)`, `init(coreCharacters:length:)`, `withCoreView` (UTF-8 view) |
| `UIColor+Tehreer` | `init(coreValue:)`, `coreValue` (ARGB) |
| `CGRect+Tehreer` | `init(_ TRRect)`, `init(inkBox:)` (empty box → `.null`) |
| `CGPoint+Tehreer`, `CGAffineTransform+Tehreer` | `init(_ TRPoint)` / `coreValue` |
| `CGPath+Tehreer` | `coreCallbacks` (TRPathCallbacks that fill a `CGMutablePath`), `make(from:transform:)` |
| `WritingDirection/ShapingOrder/BreakMode/TruncationPlace/TextAlignment/VerticalAlignment+Tehreer` | `coreValue` (+ `init(coreValue:)` when read back) |
| `Renderer+Tehreer` | `coreValue` for `Renderer.DrawStyle`, `StrokeCap`, `StrokeJoin` |
| `Typeface+Tehreer` | `init(coreValue:)`/`coreValue` (via `rawValue`) for `Typeface.Weight`, `Width`, `Slope` |
| `TRAttribute+Tehreer` | builders (`.typeSize(_)`, `.backgroundColor(_)`, `.underline(_)` …), `make(_:objects:)`, the one conversion from an `Attribute`, and `defaults(from:objects:)`, which uses it |
| `TRCustomAttributeInfo+Tehreer` | the attributes that the wrapper registers with Core (`.link`): their types, callbacks and `registerAttributes` |
| `TextReplacement+Tehreer` | `makeCoreReplacement(isBlock:)` (callbacks box, which holds the object weakly) |

Rules:
- **Registered attributes.** Core takes them once for the whole process, all in one call, and only before the first typesetter exists. So every initializer of `Typesetter` that creates a Core typesetter reads `TRCustomAttributeInfo.registerAttributes` first, and a new attribute is added to that one list (the order gives the types). The value is an object that Core retains and releases through the callbacks.
- Enum mappings are **explicit switches**, never `rawValue` casts, when the Swift raw values differ from Core's (`BreakMode.character` is 0, `TRBreakModeCharacter` is 1). `Typeface.Weight/Width/Slope` are the exception: their raw values are Core's constants, so they convert through `rawValue`.
- Naming: `coreValue` for Swift → Core, `init(coreValue:)` for Core → Swift. Use `CGRect(x)`, `CGPoint(x)` for Core structs.
- A wrapper class keeps its own `core` reference, lifetime and public API in its own file (`Typeface.swift`); only conversions go to `+Tehreer` files. New conversion needed → add to the existing file for that type, or create `<Type>+Tehreer.swift`.

## Handles, lifetimes, laziness

- A wrapper class owns one Core reference: `let core: TRFooRef`; `deinit` releases it. A wrapper that is a value (see the next paragraphs) never holds a handle itself: it holds an internal `final class <Type>Storage` that owns the handle and releases it in `deinit`, as `TypesetterStorage` and `ShapingResultStorage` do.
- **Follow Core's ownership rule.** `Create`/`Copy` returns an owned reference: release in `deinit` (or `defer`). `Get` is not retained: `Retain` before keeping it (`Typeface(retaining:)` for `TRFontFileGetTypeface`). Objects owned by a parent (runs of a line, lines of a frame, data behind a pointer) are kept alive by holding the **owner** in the Swift object (`owner`, the storage of the container, in the collection structs).
- When Core takes an attribute value (replacement, font features, typeface) it retains it; release your own reference after `TRTypesetterSetAttribute` (font features) or keep the creation reference for as long as the Swift object lives. A replacement does the latter through `ReplacementManager.shared`: one `TRReplacement` per `TextReplacement` object (and kind), so equal ranges keep merging and Core, which compares replacements by pointer, finds the texts of different typesetters equal. The manager and the callbacks box hold the object weakly, and the manager releases the entries of the objects that are gone each time it has doubled. It is plain Swift on purpose: an associated object would need the Objective-C runtime, and actors refuse one.
- Core objects are immutable and thread safe after creation → mark the wrapper `@unchecked Sendable` with a comment saying why. `Renderer` is a mutable configuration object and is not thread safe. A wrapper that needs value semantics, such as `Typesetter`, is a struct over a storage class that owns the handle and copies it before an edit (see `docs/text-layout.md`); an immutable result with no identity, such as `ShapingResult`, `GlyphRun`, `ComposedLine`, `ComposedFrame`, `BidiParagraph`, `BidiLine` or `GlyphImage`, is a `Sendable` struct over a storage class that never changes (`ShapingResult`, `GlyphRun`, `ComposedLine` and `ComposedFrame` are `Equatable` by their content with a shared-storage fast path; `BidiParagraph`, `BidiLine` and `GlyphImage` have no `==`, as nothing compares them). What a result makes on first use (the `runs` of a line, the `lines` of a frame) is cached in the storage, in a `Lazy`, so that every copy shares it. An iterator that owns a moving cursor, such as `BidiLine.MirrorIterator`, stays a class, because a copy of it would share the cursor. The rule is Apple's "structures by default, classes for identity, Objective-C interop or a shared engine".
- **Bulk data is not copied.** Per-element data that differs between the objects (glyph IDs, offsets, advances, cluster maps) is exposed as a concrete `RandomAccessCollection` struct that **the container declares itself**, like `BidiParagraph.EmbeddingLevels`: `GlyphRun.GlyphIDs`, `ShapingResult.GlyphIDs`, … Two containers never share a collection type, even when the element is the same. Each struct holds the `owner` (keeps Core's memory alive), the pointer and the count, and converts one element on every subscript access. The collections of objects made once on first use (`ComposedFrame.Lines`, `ComposedLine.Runs`) wrap the cached array.
- **Plain values for what belongs to the font.** `VariationAxis`, `NamedStyle`, `ColorPalette` and `BitmapStrike` are plain `Hashable` structs with stored properties (`[CGFloat]`, `[UIColor]` for their lists) that do not depend on the typeface. `Typeface` returns them as arrays that are built on first use and shared by the typeface and all of its variation and color instances (`Typeface.SharedProperties`, a bag of `Lazy`s that is handed to each derived instance); whichever instance is asked first reads them from its own Core typeface, as they are the same for all. What a font does not have is `nil`, not an empty array, as on Android (`variationAxes` of a font that is not variable). `variationCoordinates` and `associatedColors` differ per instance and are plain arrays too: a variation or color instance keeps the array that it was created with, as given, so it can be compared with it (Core works in `Float` and clamps coordinates), and takes the other one from the typeface it is derived from; the typeface of a font file reads its own once from Core. The count of the array must match the axes or the palette entries, as on Android.
- **Scalars are read at the spot** (`ascent`, `weight`, `isScalable`, …). Anything costly to convert and used repeatedly (names as `String`, `TText.string`, `TText.attributedString`, the runs of a line, the lines of a frame) goes through `Lazy<Value>`: `private let cache = Lazy<T>()`; `cache.get { make() }` is made once, thread safely (mutex), on first use. Never compute in `init`.
- Passing a Swift array to a `void *` context parameter passes its element buffer, not the array. Use `withUnsafeMutablePointer(to: &array) { … }` for the user data of enumeration callbacks.
- C callbacks are closures without captures: pass `self`/contexts through `Unmanaged.passUnretained(x).toOpaque()` and recover with `takeUnretainedValue()`.

## Mapping rules (Core → Swift)

| Core | Swift |
|------|-------|
| `index` + `length` | `Range<Int>` (`codeUnitRange`), always in UTF-16 code units. There are no overloads for `String.Index`: an index of another string compiles as well, and gives a wrong place. A caller that has a `Range<String.Index>` converts it with `Range(codeUnitsOf:in:)`, the only public conversion |
| `…GetStartIndex/GetEndIndex` | `codeUnitRange`, and `substring` for the text: a `Substring` of the source string, made with `String.substring(forUTF16Range:)`. The range stays exact; the slice is rounded by Swift where the range splits a surrogate pair, so it is never measured. The run of a truncation token has the range of the token's text, which may be beyond the source string, so the helper cuts the range |
| `TRBoolean` out-flag (`…Distance(…,&d)`) | initialise the out value, ignore the flag when a Swift `precondition` already range-checked |
| `TRInvalidIndex` / `NULL` for invalid | `nil` or `-1` (documented), or `precondition(…, .indexOutOfRange)` for programmer errors |
| callbacks with `TRBoolean *stop` | closures accept the `stop` parameter, ignored unless early exit is needed |
| `TRStringView` | `String(view)` (all encodings) / `withCoreView` |
| `TRColor` | `UIColor(coreValue:)` / `.coreValue` |
| `TRRect` | `CGRect(_:)`; ink boxes with `CGRect(inkBox:)` (null when empty) |
| `TRPath` | `CGPath.make(from:transform:)` |
| stroke radius | `Renderer.strokeRadius` is passed to Core as it is (default 0.5); views and SwiftUI modifiers use `strokeRadius` too |
| draw style | `Renderer.DrawStyle` (`fill`, `stroke`, `fillStroke`) ↔ `TRDrawStyle`; the property is `drawStyle` |
| truncation | `truncationPlace` + `isTruncationEnabled` map to `TRFrameResolverSetTruncationPlace` and `…SetTruncationEnabled`; views and SwiftUI expose both |
| `TRTypefaceRef` returned by Core | map back to the Swift object through a dictionary kept by the owner (`CoreTextObjects.typefaces`, `TypefaceManager.State.typefaces`) |

## State the wrapper may keep

Only what Core cannot provide: the Swift object for a Core pointer (typefaces, replacements: `CoreTextObjects`), the Swift object of a registered Core typeface in `TypefaceManager` (tags and family IDs are Core's own `Int`s, nothing is mapped), the typesetter of a `FrameResolver` and the typeface and glyph cache of a `Renderer` (Core gives back only its own pointer), the CoreGraphics layer cache attached to a glyph image (`TRGlyphImageSetNativeData`, read through `GlyphImage.layer`; its size is told to Core with `TRGlyphImageSetNativeByteCount`, so that the glyph cache counts it), and the Core replacement of each `TextReplacement` (`ReplacementManager`). Everything else is asked from Core each time.

## Gotchas

- `Typeface` has no initializers from a path, data or stream: use `FontFile(path:)`/`FontFile(data:)`/`FontFile(stream:)` and `.typefaces.first`; a face with named styles has one typeface per style (do not expand them in Swift).
- `Renderer.glyphImage(forGlyph:)`/`strokeImage(forGlyph:)` return a `GlyphImage` (a struct over a `GlyphImageStorage`) that owns the +1 `TRGlyphImageRef` of `TRRendererCreate…Image` (no pixels are exposed, only `layer`); `glyphPath(for:)` is the single glyph path (`TRRendererCreateGlyphPath`), `generatePath(…)` the run path. `Renderer.foregroundColor` (not fill) and `obliqueness` (Core ratio, not an angle; positive leans right, as `Attribute.obliqueness`) follow Core.
- `SFNTTag` must accept a space as any byte (`0x20…0x7E`): Core returns tags such as `URD `.
- `dataOfTable(_:offset:length:)` pads nothing: it returns fewer bytes at the end of a table and `nil` past it; table readers pad to the newest version length themselves.
- The collection structs are not `Array`: use `Array(collection)` where an array is needed (tests, demo).
- `TypefaceManager` keeps Swift objects alive while registered (Core retains the Core typeface only).
