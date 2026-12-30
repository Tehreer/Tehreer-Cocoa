# Bridging Tehreer Core

Tehreer-Cocoa is a Swift library with a C engine inside. The engine, [Tehreer Core](https://github.com/Tehreer/Tehreer-Core), reads fonts, shapes text, breaks lines and works out where every glyph goes. The Swift code gives all of that an API that feels at home on Apple platforms.

This guide is about the border between the two: how a call crosses it, who owns what, and why the Swift types are built the way they are. What the library does with text is the subject of [Text layout and drawing](TextLayout.md), and the views have [a guide of their own](ViewsDemo.md).

## Two layers

```
Your app
   │
   ▼
TehreerCocoa   Swift: Typesetter, Typeface, Renderer, TLabel, StyledText …
   │
   ▼
Tehreer Core   C: TRTypesetter, TRTypeface, TRRenderer …
   │
   ▼
FreeType, HarfBuzz, SheenBidi, libunibreak
```

The same Core also sits under Tehreer-Android. That is why the logic lives there: a bug in line breaking is fixed once, and a paragraph is laid out the same way on both platforms. The Swift layer keeps only what belongs to Apple, such as `UIColor`, `CGContext`, `NSAttributedString` and the views.

As a result, most Swift members are short. This is all there is to a typical one:

```swift
public func computeInkBox(forGlyph glyphID: GlyphID) -> CGRect {
    return CGRect(TRRendererComputeGlyphInkBox(trRenderer, glyphID))
}
```

It converts the arguments, calls one C function and converts the result. If a member needs more than that, the missing piece usually belongs in Core.

The C module is imported with `internal import Tehreer`, so no `TR…` type can appear in the public API. Someone who uses the library never needs to know that Core is there. The bidirectional and script classes in `Source/Unicode` work the same way over [SheenBidi](https://github.com/Tehreer/SheenBidi).

## Who owns a Core object

Core objects are reference counted, but Swift's ARC knows nothing about them. The names of the C functions tell who is responsible for a reference:

- **`Create` and `Copy`** hand you a reference that you have to release.
- **`Get`** only lends you the object. To keep it, you have to retain it.

In Swift, a class takes over that duty: it keeps the reference in a property and releases it in `deinit`. The property is named after the C type, as Apple does with `cgColor` and `ctFont`: `trTypeface` for a `TRTypefaceRef` of Core, and `sbLine` for an `SBLineRef` of SheenBidi. From then on, ARC does the rest.

```swift
deinit {
    TRTypefaceRelease(trTypeface)
}
```

Some memory has no reference count of its own. The glyph IDs of a run, for example, are an array inside the run. Whatever points into such memory also holds the object that owns it, so the memory cannot disappear while it is being read.

Values that are passed the other way are easier. When a typeface, a set of font features or a replacement is set on a text, Core retains it by itself.

## Structs on the outside, classes on the inside

A line of text is a value: it has no identity, and it never changes. So `ComposedLine` is a struct. A struct has no `deinit` though, and something has to release the Core object. The answer is a small internal class inside the struct, its `Storage`:

```swift
public struct ComposedLine {
    final class Storage {
        let trComposedLine: TRComposedLineRef
        …
        deinit { TRComposedLineRelease(trComposedLine) }
    }

    private let storage: Storage
}
```

Copying the struct copies one reference, and the last copy to go releases the Core object. `ShapingResult`, `GlyphRun`, `ComposedFrame`, `BidiParagraph`, `BidiLine` and `GlyphImage` are built the same way. `Typesetter` is too, with one addition: it can be edited, so it copies its storage when it has to. [Text layout and drawing](TextLayout.md#editing-a-text) explains how.

Types stay classes where identity matters. A `Typeface` is a shared resource, and two of them are the same only if they are one object. A `Renderer` or a `FrameResolver` is a set of settings that you change over time. `BidiLine.MirrorIterator` is a class because it owns a cursor that moves, and two copies of a struct would be moving the same one.

### Threads

Most Core objects never change once they are made, so they can be read from any thread. The compiler cannot see that, because all it has is a C pointer. That is why the storage classes are marked `@unchecked Sendable`. The public types are plain `Sendable`, so that the compiler checks their properties. In `Typeface` and `GlyphCache`, which hold the pointer themselves, only the pointer is marked `nonisolated(unsafe)`. `ViewAttachment` has to stay unchecked, as Swift accepts nothing else for a class that can be subclassed. `Renderer` and `FrameResolver` are the exceptions: they are meant to be changed, so each thread should have its own.

## Nothing is converted until it is asked for

A frame of a long article can have thousands of lines, and most of them are never looked at. Turning everything into Swift objects up front would waste time and memory, so the wrapper waits. There are three cases:

- **Single values**, such as `ascent` or `weight`, are read from Core each time. That is only a function call.
- **Objects and strings**, such as the lines of a frame or the name of a typeface, are made the first time they are asked for and then kept. A small helper called `Lazy` does this. It makes the value only once, even if several threads ask at the same moment.
- **Long lists of numbers**, such as glyph IDs and advances, are not copied at all. `GlyphRun.GlyphIDs` and its siblings are collections that look straight into the memory of Core and convert an element when you read it.

Those collections behave like arrays, but they are not of the type `Array`. If you need one, write `Array(run.glyphIDs)`. Each container declares its own, so `GlyphRun.GlyphIDs` and `ShapingResult.GlyphIDs` are separate types, just as `String.UTF8View` and `Substring.UTF8View` are.

### What belongs to the font

`VariationAxis`, `NamedStyle`, `ColorPalette` and `BitmapStrike` are the opposite: plain structs that copy what they need and do not depend on the typeface. There are only a few of each in a font, and an app often wants to keep them around.

A typeface shares them with every variation and color instance that is derived from it, because they describe the font and not the instance. They are read only once, by whichever instance is asked first. `variationCoordinates` and `associatedColors` do differ between instances. An instance gives back exactly the values it was created with, so you can compare them with your own, even though Core rounds them to `Float` and limits coordinates to the range of their axis.

When a font lacks one of the optional features, the answer is `nil` and not an empty array. A font that is not variable has no list of axes at all.

## Positions in a text

Every position in the library is an `Int` that counts UTF-16 code units, and every range is a `Range<Int>` named `codeUnitRange`. This is how Core counts, and it is also what `NSString` and `NSRange` use.

The name of a method or the label of its parameter always says so, as in `makeFrame(codeUnitRange:)`, `setAttribute(_:inCodeUnitRange:)`, `selectionRects(forCodeUnitRange:)`, `attributes(forCodeUnitAt:)` and `indexOfCodeUnit(at:)`. A plain `in:` or `at:` would hide the unit where the range is written, which is where `string.count` gets passed by mistake.

Swift strings have their own idea of a position, `String.Index`, and mixing the two is an old source of trouble. An index that was taken from one string compiles just as well with another, and then points to the wrong place. The library therefore takes no `String.Index` at all. If you have a range that came from Swift, convert it once:

```swift
let word = string.range(of: "word")!
let line = typesetter.makeSimpleLine(codeUnitRange: Range(codeUnitsOf: word, in: string))
```

In the other direction, results such as lines and runs have a `substring`. It is a slice of the original string, so its indices are valid there.

A range can cut an emoji in half, since many emoji take two code units. `codeUnitRange` keeps such a range exactly as it is. Half an emoji is not valid text, though, so Swift moves the edge of `substring` to the start of the character. This is why lengths should be taken from `codeUnitRange` and never measured on the substring.

## Calling back into Swift

Core sometimes has to call Swift: to list the registered typefaces, to draw a glyph, or to ask how much room an image needs. A C function pointer cannot capture anything, so the closure receives its context through a raw pointer:

```swift
callbacks.fillRect = { (user, rect, color) in
    Unmanaged<Renderer>.fromOpaque(user!).takeUnretainedValue()
        .fillRect(rect, color: color)
}
```

`Unmanaged` turns an object into a pointer and back. An array is different: passing `&array` where C expects a raw pointer passes the *elements*, not the array. To let a callback append to an array, wrap it with `withUnsafeMutablePointer(to:)`, as `TypefaceManager.availableTypefaces` does.

## What the wrapper remembers

The wrapper asks Core instead of keeping copies, because two copies of the same fact can disagree. It remembers only what Core has no way to give back:

- **The Swift object behind a Core pointer.** Core knows a `TRTypeface`, not your `Typeface`. Each text keeps a small table of the typefaces and replacements it was given (`CoreTextObjects`), and hands it on to its lines, frames and runs. `TypefaceManager` keeps a similar table, which also keeps the registered typefaces alive.
- **Objects that were assigned to a property**, such as the typesetter of a `FrameResolver`, or the typeface and the glyph cache of a `Renderer`.
- **The drawing layer of a glyph.** A `CGLayer` is made the first time a glyph is drawn, and attached to the glyph's image in Core. The wrapper also tells Core how large the layer is, so that the glyph cache counts it against its capacity.
- **The Core side of each `TextReplacement`.** `ReplacementManager` makes sure that one replacement object always has the same Core object, because Core compares replacements by their pointers. It holds your object weakly and cleans up after the ones that are gone.

## Attributes that Core does not know

Core has no notion of a web link, but it lets a wrapper register attributes of its own. It then stores their values, moves them along as the text is edited and compares them, without knowing what they mean. `.link` is made this way, with an `NSURL` as its value.

Core accepts the registration once in the life of the process, and only before the first typesetter exists. For this reason, every initializer that creates a typesetter first touches `TRCustomAttributeInfo.registerAttributes`, a static property that does the work the first time it is read. Another attribute would be added to the same list, whose order decides the numbers of the types.

## Finding your way in `Source/Bridging`

The conversions between C and Swift types live in `Source/Bridging`, with one file for each type that is extended. A type goes to Core through `coreValue` and comes back through `init(coreValue:)`. Core Graphics types read more naturally as `CGRect(rect)` and `CGPoint(point)`.

| File | What it converts |
|------|------------------|
| `String+Tehreer` | Strings of Core in any encoding, and Swift strings for the length of a call (`withCoreView`) |
| `UIColor+Tehreer` | Colors, which Core keeps as 8-bit ARGB |
| `CGPoint+Tehreer`, `CGRect+Tehreer`, `CGAffineTransform+Tehreer` | Geometry. An empty ink box becomes `CGRect.null` |
| `CGPath+Tehreer` | Glyph outlines |
| `Renderer+Tehreer`, `Typeface+Tehreer` | The enums nested in these types, such as `Renderer.DrawStyle` and `Typeface.Weight` |
| `BreakMode+Tehreer`, `TextAlignment+Tehreer`, … | One enum each |
| `FontFeature+Tehreer` | Font features, which are sorted on the way to Core, as it compares them in their order and a Swift set has none |
| `TRAttribute+Tehreer` | Text attributes and their values |
| `TRCustomAttributeInfo+Tehreer` | The registration of `.link` |
| `TextReplacement+Tehreer` | The callbacks through which Core asks a replacement for its room |

Enums are converted with a `switch` that names every case, since the numbers do not always match: `BreakMode.character` is 0 in Swift and 1 in Core. The weight, width and slope of a typeface are the exception. Their raw values are the constants of Core, so they are converted directly.

## From C to Swift

If you know the C API, this is what its patterns turn into:

| In Core | In Swift |
|---------|----------|
| An index and a length, or `GetStartIndex` and `GetEndIndex` | `codeUnitRange`, with `substring` for the text |
| `TRInvalidIndex` or `NULL` for "nothing found" | `nil`, or `-1` where the documentation says so |
| An index that is out of range | A failed `precondition`, as it is a mistake in the calling code |
| `TRBoolean` along with an output parameter | The value itself |
| `TRTypefaceRef` | The same `Typeface` object that you gave to Core |
| `TRDrawStyle` | `Renderer.DrawStyle` |
| `SetTruncationPlace` and `SetTruncationEnabled` | `truncationPlace` and `isTruncationEnabled`, also two separate settings |

Default values are the ones of Core. The stroke radius, for instance, is 0.5 on both sides.

## Details that may surprise you

- **Typefaces come from font files.** `Typeface` has no initializer that takes a path. Create a `FontFile` and pick from its `typefaces`. A variable font with named styles gives one typeface for each style.
- **Tags may contain spaces.** An OpenType tag always has four characters, and shorter names are padded, as in `"URD "`.
- **Reading past the end of a font table is not an error.** `dataOfTable(_:offset:length:)` returns fewer bytes near the end of a table and `nil` after it.
- **Obliqueness is a ratio, not an angle.** It tells how far a point moves to the right for each unit above the baseline.
- **A glyph image gives no access to its pixels.** `GlyphImage` has a `layer` that is ready to be drawn. For an outline, use `glyphPath(for:)`, or `generatePath(glyphIDs:offsets:advances:)` for a whole run.
- **An unusual weight reads as `.regular`.** A font may declare any number as its weight, such as 350 or 950, while `Typeface.weight` knows only the hundreds from `.thin` to `.heavy` and falls back to `.regular` for the rest. The `wght` axis of a variable font is not affected, as Core rounds it to the nearest named weight. Matching is not affected either, because Core compares the numbers themselves.
