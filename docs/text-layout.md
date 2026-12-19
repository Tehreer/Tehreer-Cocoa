# Text, layout and drawing

Read this before working on `Typesetter`, text attributes, `TypefaceManager`, `FrameResolver`, glyph buffers, `Renderer` or drawing. Repo rules are in `AGENTS.md`; handles, lifetimes and mapping rules are in [bridging.md](bridging.md).

## Typesetter

Core merged the text into the typesetter, so Swift has no separate text class. `Typesetter` is **one struct**, a value like `String`: `let` is a text that does not change, `var` is a text that can be edited (`beginEditing`/`endEditing`, `append`, `insert`, `delete`, `replace`, `setString`, `setAttribute(s)`, `removeAttribute` are `mutating`). It exposes the text (`string`, `attributes(at:)`, `attributedString`), boundaries (`findBoundary`, `boundaryRange`) and the lines. Default attributes (typeface, size, ...) are given when a typesetter is created, never later.

The struct holds an internal `TypesetterStorage` class, which owns the `TRTypesetter`, the `objects` of the text, the replacement cores and the lazy string caches, and releases them in `deinit`. It is **copy on write**: every editing member starts with `makeEditable()`, which makes a mutable copy of the Core text (`TRTypesetterCreateMutableCopy`) when Core cannot edit the text (it was made as immutable) or when the storage is shared (`isKnownUniquelyReferenced` is false), and edits in place otherwise. The first edit of a shared or immutable text therefore costs O(length); the edits after it are in place. Anything that must keep the text as it was holds a copy of the struct, never the Core pointer alone: `FrameResolver.typesetter` is a stored property, so the resolver keeps the storage shared and an edit of the original goes to a copy (Core retains its typesetter, but would see the in-place edit). Lines and frames copy what they need, so they do not depend on the typesetter. **Threads:** copies may be read and edited from different threads (a shared storage is only read, the string caches are `Lazy`, and Core counts references atomically), but a single variable is not synchronized, as with `Array`: `makeEditable()` checks uniqueness and swaps `storage` without a lock, so two threads must not touch the same variable while one of them changes it. `TypesetterThreadingTests` covers the copies and runs clean under the Thread Sanitizer (`-enableThreadSanitizer YES`). `Typesetter` is `Equatable`: copies that share the storage are equal at once (O(1)), otherwise the lengths, the default attributes and the attributed strings that are made of Core are compared (O(length)), so the SwiftUI views use `==` to tell whether the text changed. It is not `Hashable`. An edit that changes several attributes in Core (`setAttributes(_:in:)`, setting or removing a `.paragraphStyle`) runs in a batch of its own, joining the caller's batch if there is one, so each paragraph is shaped once, not once per attribute.

Core shapes each paragraph when it is made or changed, and an editing batch defers that to `endEditing()`: attributes can be set and removed inside a batch (build a text with many attributes in one, as `Typesetter(text:)` does), but no line, break, boundary or copy is available there, and a copy of the struct made in a batch cannot be edited (precondition). All members talk in `NSAttributedString.Key`s:

| Key | Core attribute |
|-----|----------------|
| `.typeface` (`Typeface`), `.typeSize`, `.scaleX`, `.scaleY`, `.baselineOffset`, `.obliqueness` | Typeface, TypeSize, ScaleX, ScaleY, BaselineOffset, Obliqueness |
| `.replacement` (`TextReplacement`) | Replacement (one per object, via `makeCoreReplacement`; `ViewAttachment` decides inline/block) |
| `.foregroundColor`, `.backgroundColor` | ForegroundColor, BackgroundColor |
| `.underlineStyle`, `.strikethroughStyle` (non-zero) | Underline, Strikethrough (zero removes) |
| `.underlineColor` / `.strikethroughColor` | DecorationColor (one colour for both; underline wins in `setAttributes`) |
| `.language` (BCP 47 string) | Language (`TRShapingEngineGetLanguageTagForName`) |
| `.fontFeatures` (`[SFNTTag: Int]`) | FontFeatures |
| `.paragraphStyle` | alignment (always), indents, spacing, line heights (only when non-zero) |

`Typesetter(text: NSAttributedString, defaultAttributes:)` builds an editable typesetter (string first, then the attributes, in a batch), then an immutable Core copy of it, which is thread safe and is copied again on the first edit; `attributes(at:)`/`attributedString` convert back (the original string is returned when the text came from one). To support a new Core attribute: add a builder in `TRAttribute+Tehreer`, a case in `Typesetter.setAttribute`/`removeAttribute`, the reverse case in `Typesetter.attributes(at:)`, a custom `NSAttributedString.Key` in `NSAttributedString+Keys.swift` if UIKit has none, and a test.

Core has no view-level object: `TLabel` and `TTextView` (a `UIScrollView` over a `TextContainer`) keep the platform logic (typesetting in the background, line views and their recycling, the line locator operation, link interaction, view attachments, the scroll anchor) and use `FrameResolver`, `ComposedFrame`, `LineLocator` and the `Typesetter` directly.

## Typeface registry, frame resolver, glyph buffers

- `TypefaceManager.register(_:forTag:familyID:)` passes `TypefaceTag`/`TypeFamilyID` (both `Int`, 0 = none) straight to `TRTypefaceManagerRegisterTypeface` and preconditions on failure (already registered, tag taken). `typeface(forTag:)`, `tag(of:)` (0 when none), `familyID(of:)`, CSS matching by ID or by name, `availableTypefaces`, `availableFamilies` all ask Core; the only state is `[TRTypefaceRef: Typeface]` behind a `Locked`.
- `FrameResolver` owns a `TRFrameResolverRef` created in `init` and pushes every property to Core in its `didSet` (Core has no getters, so `init` also sends the defaults of the Swift properties). `makeFrame` only calls `TRFrameResolverCreateFrame`. `truncationPlace` (non-optional, `.end`) and `isTruncationEnabled` (default `false`) mirror the two Core setters; never fold them into one optional. It is a mutable configuration object, not thread safe.
- **Glyph buffers are not copied.** `Renderer.generatePath/computeInkBox/drawGlyphs` are generic over `RandomAccessCollection` of `GlyphID`, `CGPoint` and `CGFloat`. The glyph collections of `GlyphRun` and `ShapingResult` (`GlyphIDs`, `GlyphOffsets`, `GlyphAdvances`, each declared by its container) adopt the internal `CoreBacked` protocol, which gives the renderer the memory of Core with no copy; `Renderer.withContiguousBuffer` also reads a contiguous collection whose elements already are of Core's raw type without a copy (a `[GlyphID]`); anything else, such as `[CGPoint]` or `[CGFloat]` whose elements are wider than Core's `TRPoint` and `TRFloat`, is converted into a temporary buffer. A `CoreBacked` collection must have the element type that the renderer pairs with Core's raw type.

## Drawing

Core draws; Swift supplies primitives.

- `GlyphRun.draw`, `ComposedLine.draw`, `ComposedFrame.draw` call `TRGlyphRunDraw`, `TRComposedLineDraw`, `TRComposedFrameDraw` inside `renderer.withDrawing(in: context, objects:)`. `ComposedLine.draw` subtracts the line origin so that it draws at the current position of the context (Core adds it).
- `Renderer.init` installs `TRDrawCallbacks` (`drawGlyphImage`, `fillRect`, `drawReplacement`) with the renderer as user data; `deinit` clears them. No `drawGlyphPath`. `withDrawing` works in pixel space (rounds the device translation, scales by `1 / renderScale`) and stores the context and the replacement objects for the callbacks.
- Every `Renderer` property is pushed to Core in its `didSet`; Core restores the renderer after drawing, so there is no sync step.
- Glyph callbacks stay cheap: `saveGState` only for a clip or a visible shadow, cache the last `CGColor`, bitmap-font images are scaled by `scaleX/scaleY`.

## Gotchas

- `ComposedLine.runs` (visual order), `GlyphRun.isBackward/scaleX/scaleY`, `Typesetter.makeSimpleLine(codeUnitRange:layoutWidth:)` (width 0 = no frame; there is no frame line), `LineLocator(frame:renderer:)` is public (no `makeLineLocator`). `ComposedFrame.indexOfLine(forCodeUnitAt:)` gives the last line for the frame end. `Typeface.Weight/Width/Slope` stay Swift enums with Core's raw values; Core returns the raw OS/2 weight, which may lie between the constants.
- A `ComposedFrame` is a struct over a `ComposedFrameStorage` that owns the Core frame, the source string, `CoreTextObjects` and the `Lazy` cache of its lines, which every copy shares; `ComposedFrame.isSame(_:_:)` compares the storage, which the views use where they compared frames by `===`. A `ComposedLine` is a struct over a `ComposedLineStorage` that owns the Core line, the source string, `CoreTextObjects` and the `Lazy` cache of its runs, which every copy shares. A `GlyphRun` is a struct over a `GlyphRunStorage` that holds the retained Core run, the source string and `CoreTextObjects` (one reference to copy, not three); it finds its `Typeface`/`TextReplacement` through `CoreTextObjects`; every object that makes runs (`Typesetter`, `ComposedLine`, `ComposedFrame`) passes the same value on.
