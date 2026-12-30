# Text layout and drawing

This guide follows a piece of text from a string to pixels on the screen. It introduces the types you meet on the way, and explains how they work inside.

All the hard parts, such as shaping, line breaking and alignment, happen in Tehreer Core. How Swift talks to it is described in [Bridging Tehreer Core](Bridging.md).

## The journey of a text

```
String + attributes ──▶ Typesetter ──▶ FrameResolver ──▶ ComposedFrame ──▶ Renderer ──▶ CGContext
                                                              │
                                                         ComposedLine
                                                              │
                                                           GlyphRun
```

In code, the whole trip takes a few lines:

```swift
let typesetter = Typesetter(
    string: "اردو زبان",
    defaultAttributes: [.typeface(typeface), .typeSize(24)]
)

let resolver = FrameResolver()
resolver.typesetter = typesetter
resolver.frameWidth = 320
resolver.fitsVertically = true

if let frame = resolver.makeFrame(codeUnitRange: 0 ..< typesetter.length) {
    frame.draw(with: Renderer(), in: context, at: .zero)
}
```

1. The **`Typesetter`** holds the text and shapes it. Shaping picks the glyphs, which for Urdu or Arabic depend on the neighbours of each letter.
2. The **`FrameResolver`** breaks the text into lines that fit a width, and places them.
3. The result is a **`ComposedFrame`** with its **`ComposedLine`**s. Each line consists of **`GlyphRun`**s, which are stretches of glyphs with the same look and direction.
4. The **`Renderer`** draws them into a `CGContext`.

You can leave the path at any point. A typesetter also makes single lines, for when you want to place them yourself: `makeSimpleLine`, `makeTruncatedLine` and `makeJustifiedLine`. If all you want is glyphs, `ShapingEngine` works without any layout.

## Attributes

The look of a text is described by `Attribute`, an enum with one case for each thing you can set:

```swift
typesetter.setAttribute(.foregroundColor(.red), inCodeUnitRange: 0 ..< 4)
typesetter.setAttributes([.underline(true), .decorationColor(.blue)], inCodeUnitRange: 5 ..< 9)
typesetter.removeAttribute(.foregroundColor, inCodeUnitRange: 0 ..< 2)
```

The ranges count UTF-16 code units, like every range in the library. The end of a string is therefore `string.utf16.count` and not `string.count`, which is smaller when the text has an emoji or a combining mark. [Bridging.md](Bridging.md) has more on positions in a text.

`Attribute.Name` is the same list without the values, for reading or removing an attribute.

**Default attributes** are given when a typesetter is created, and fill in whatever the text does not set. Any attribute can be a default except a replacement, which would replace every paragraph as a whole. When you ask a text for its attributes, you get only those that were set on it. The defaults stay in `defaultAttributes`.

This explains the difference between `.underline(false)` and no underline attribute at all. The first is a value, so it turns off a default underline. Removing the attribute lets the default show through again.

Some attributes, such as `.textAlignment` and the indents, describe **whole paragraphs**. Setting two different ones on parts of the same paragraph does not split it, and they are not removed from only a part of a paragraph.

Two more things are good to know. A **link** also splits the glyph runs where it begins and ends, so every run can tell its `link`, and text that is inserted right after a link becomes a part of it. And **values are kept the way Core stores them**: numbers as `Float` and colors with 8 bits for each component, so a value you read back may differ slightly from the one you set.

### Attributed strings

`Typesetter(text:)` accepts an `NSAttributedString`, and `attributedString` gives one back. These are conversions for convenience. The text itself is always stored as `Attribute`s, so the core of the API does not depend on a type that exists only on Apple platforms.

The conversion understands these keys and drops all others:

| Key | Becomes |
|-----|---------|
| `.typeface`, `.typeSize`, `.scaleX`, `.scaleY`, `.baselineOffset`, `.obliqueness` | The attribute of the same name |
| `.foregroundColor`, `.backgroundColor`, `.fontFeatures`, `.replacement` | The attribute of the same name |
| `.underlineStyle`, `.strikethroughStyle` | `.underline` and `.strikethrough`. A style of zero means `false` |
| `.underlineColor`, `.strikethroughColor` | `.decorationColor`, a single color for both. The underline wins |
| `.link` | `.link`, from a `URL` or a `String` |
| `.language` | `.language`, from a name such as `ur-PK` |
| `.paragraphStyle` | The alignment, and any indents, spacing and line heights that are not zero |

The value of `.fontFeatures` is a `Set<FontFeature>`, such as `[FontFeature(tag: "liga", value: 0)] as Set`. An array or a dictionary is dropped without a warning, since the compiler does not check the values of an attributed string.

On the way back, the language, the number of first indent lines and the default attributes are left out, as they have no counterpart.

### Replacements

A replacement puts something else in the place of a character: an icon, a formula, or even a live view. Implement `TextReplacement`, tell it how much room you need, and draw into the context you are given.

Set it on a single character, ideally the object replacement character `U+FFFC`. A line can break inside a longer range, and a space or a newline still acts as one, even when something else is drawn in its place.

Layout often runs in the background, and that is when a replacement is asked for its size. This is why the protocol requires `Sendable`.

`ViewAttachment` is a replacement that shows a `UIView`. [Views and demo](ViewsDemo.md#views-inside-a-text) tells more about it.

## The typesetter

### A text is a value

`Typesetter` behaves like `String`. It is a struct, a copy is independent of the original, and `let` or `var` decides whether it can be edited.

Copying is cheap, because copies share their storage until one of them is edited. This is known as *copy on write*, and Swift's own collections do the same. Before each edit, the typesetter checks two things: whether anyone else shares the storage, and whether Core can edit the text at all, since a text made from a string is created as immutable. If the storage cannot be edited in place, it is copied first. So the first edit may cost time in proportion to the length of the text, and the ones after it do not.

Sharing has a benefit that is easy to miss. A `FrameResolver` keeps its own copy of the typesetter, so editing your variable never changes the text under a resolver that is still using it. Lines and frames go further and do not need the typesetter at all once they are made.

### Editing a text

Core shapes a paragraph again after each change to it. When you make many changes, group them into a batch, and each paragraph is shaped once at the end:

```swift
var typesetter = Typesetter(defaultAttributes: [.typeface(typeface), .typeSize(18)])

typesetter.beginEditing()
typesetter.append("Hello world")
typesetter.setAttribute(.foregroundColor(.gray), inCodeUnitRange: 0 ..< 5)
typesetter.setAttribute(.underline(true), inCodeUnitRange: 6 ..< 11)
typesetter.endEditing()
```

Until the batch ends, the text is not shaped, so you cannot make lines, look for boundaries or edit a copy of it. Batches do not nest. `setAttributes` with several attributes makes a batch of its own, unless you have already started one.

### Threads

Different copies can be read and edited on different threads. A single variable must not be, just like an `Array`: nobody may read it while someone else is changing it. `TypesetterThreadingTests` covers this, and it is worth running with the Thread Sanitizer after changing the storage.

### Equality

Two typesetters are equal if they have the same characters, the same attributes and the same defaults. Copies that still share their storage are equal at once. Otherwise Core compares the whole text.

## Choosing a typeface

You can hand a `Typeface` straight to a text, or register it with `TypefaceManager` and look it up later. A typeface can be registered with a **tag**, a number that identifies this one typeface, and with a **family ID**, which groups the typefaces that belong together. Zero stands for none. Without a family ID, typefaces are grouped by the family name in the font.

The manager finds the best match for a style by the rules of CSS Fonts Level 4, the same ones a browser follows:

```swift
let bold = TypefaceManager.default.typeface(
    forFamilyName: "Noto Nastaliq Urdu", width: .normal, weight: .bold, slope: .plain
)
```

There is one registry for the whole process. Registering the same typeface twice, or using a tag that is taken, is a programming error and stops the app.

## Frames, lines and runs

A `FrameResolver` holds the settings of a layout: the size, the alignment, the spacing, the number of lines, truncation and justification. It is meant to be reused, but only by one thread at a time.

Truncation has two settings on purpose. `isTruncationEnabled` turns it on, and `truncationPlace` says where the "…" goes. This way, you can turn truncation off without forgetting the place.

The results never change once they are made:

- A **`ComposedFrame`** knows its size and its lines, and can tell which line is at a point or a position.
- A **`ComposedLine`** has an origin, an ascent and a descent. Its `runs` are in *visual* order, from left to right, which for bidirectional text is not the order of reading.
- A **`GlyphRun`** has the glyphs, their positions, and the look they share.

A run also has a *cluster map*, which connects characters to glyphs. The two rarely match one to one: a ligature is one glyph for several characters, and an accented letter can be several glyphs for one. Placing a caret and finding the character under a finger both rely on it.

Results are equal if they show the same thing: the same `substring` at the same `codeUnitRange`, with the same measures, glyphs and looks. Typefaces and replacements have to be the same objects. Text elsewhere in the source string plays no part. If a run or a line gets a new property that is visible on the screen, the comparison should include it.

One detail about truncated lines: the run of the "…" has positions in the token's own text and not in yours, so its `substring` is not meaningful.

## Drawing

Core decides what is drawn where, and in which order: backgrounds, glyphs, underlines, shadows. It cannot draw into a `CGContext` though. So `Renderer` gives it a handful of callbacks, and Core calls them with coordinates that are ready to use:

| Callback | What Swift does |
|----------|-----------------|
| `drawGlyphImage` | Draws the image of a glyph, clipped if it is a part of a ligature |
| `fillRect` | Fills a background, an underline or a strikethrough |
| `drawReplacement` | Lets a `TextReplacement` draw itself |
| `beginShadow`, `endShadow` | Collects what is between them in one layer, so that it casts a single shadow |

These run for every glyph, so they do as little as possible. The last color is remembered, and the state of the context is saved only when something is clipped.

`GlyphRun.draw`, `ComposedLine.draw` and `ComposedFrame.draw` all go through `Renderer.withDrawing`. It switches the context to whole device pixels for a moment, because glyph images look sharp only when they line up with the pixels. This is also why `renderScale` should match the scale of the screen.

All three take a point. For a frame it is the top left corner. For a line it is the corner of its frame too, and the `origin` of the line is added to it, so the lines of a frame can be drawn one by one at the same point. For a run it is where the run starts on its baseline, and its `origin` is not added.

The images come from a `GlyphCache`, which keeps recently used glyphs up to a number of bytes. All renderers share `GlyphCache.default` unless you give them another.

### Drawing glyphs yourself

`Renderer` can also work with bare glyphs. `drawGlyphs`, `computeInkBox` and `generatePath` accept any random access collection of glyph IDs, offsets and advances:

```swift
renderer.typeface = run.typeface
renderer.typeSize = run.typeSize
renderer.scaleX = run.scaleX
renderer.scaleY = run.scaleY
renderer.obliqueness = run.obliqueness
renderer.writingDirection = run.writingDirection
renderer.drawGlyphs(
    in: context,
    glyphIDs: run.glyphIDs,
    offsets: run.glyphOffsets,
    advances: run.glyphAdvances
)
```

The collections of a `GlyphRun` or a `ShapingResult` reach Core without being copied, thanks to an internal protocol called `CoreBacked`. An array of glyph IDs is passed on as it is as well. Arrays of `CGPoint` and `CGFloat` have to be converted first, because Core works with `Float`.

Apart from the typeface and the glyph cache, a renderer stores nothing in Swift. Its properties read and write the settings of Core directly.

## Adding a new attribute

When Core learns a new attribute, these are the places that have to know about it:

1. `Attribute` gets a case, and `Attribute.Name` gets its name.
2. `TRAttribute+Tehreer.swift` learns the Core type of the name, and how to make the Core value.
3. `Typesetter.makeAttribute(of:)` reads it back from Core.
4. If a key of `NSAttributedString` stands for it, both conversions in `Attribute.swift` learn about it.
5. `GlyphRun` exposes it, and compares it in `==`, if it changes how a run looks.
6. `TypesetterTextTests` gets a sample value. Its tests go over every attribute, so they cover the new one at once.

The compiler reminds you of the first two steps, and of the conversion to an attributed string, because their `switch` statements name every case. The other places stay silent if you forget them.
