# Text, layout and drawing

Read this before working on `Typesetter`/`MutableTypesetter`, text attributes, `TypefaceManager`, `FrameResolver`, glyph buffers, `Renderer` or drawing. Repo rules are in `AGENTS.md`; handles, lifetimes and mapping rules are in [bridging.md](bridging.md).

## Typesetter and MutableTypesetter

Core merged the text into the typesetter, so Swift has no separate text class. `Typesetter` exposes `TRTypesetter` (immutable, thread safe): the text (`string`, `attributes(at:)`, `attributedString`), boundaries (`findBoundary`, `boundaryRange`) and the lines. `MutableTypesetter` exposes the mutable one (begin/endEditing, append, insert, delete, replace, setString, setAttribute(s), removeAttribute). Default attributes (typeface, size, ...) are given when a typesetter is created, never later. Core shapes each paragraph when it is made or changed, and an editing batch defers that to `endEditing()`: attributes can be set and removed inside a batch (build a text with many attributes in one, as `MutableTypesetter(attributedString:)` does), but no line, break, boundary or copy is available there. Both talk in `NSAttributedString.Key`s:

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

`Typesetter(text: NSAttributedString, defaultAttributes:)` builds a mutable typesetter (string first, then the attributes, outside a batch), then an immutable copy; `attributes(at:)`/`attributedString` convert back (the original string is returned when the text came from one). To support a new Core attribute: add a builder in `TRAttribute+Tehreer`, a case in `MutableTypesetter.setAttribute`/`removeAttribute`, the reverse case in `Typesetter.attributes(at:)`, a custom `NSAttributedString.Key` in `NSAttributedString+Keys.swift` if UIKit has none, and a test.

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
- A `GlyphRun` finds its `Typeface`/`TextReplacement` through `CoreTextObjects`; every object that makes runs (`Typesetter`, `ComposedLine`, `ComposedFrame`) passes the same value on.
