# Views and demo

Most apps never touch a typesetter. They use one of the four views, which put the pieces of [Text layout and drawing](TextLayout.md) together:

| | Short text | Long text that scrolls |
|---|---|---|
| **UIKit** | `TLabel` | `TTextView` |
| **SwiftUI** (iOS 15 and later) | `StyledText` | `ScrollableText` |

Each of them takes a plain string, an `NSAttributedString` or a `Typesetter` that you prepared yourself. This guide explains how they work inside, and then takes a look at the demo app.

## Short text

`TLabel` and `StyledText` lay out the whole text at once, on the main thread. That is fine for a few paragraphs, and the view is never empty while it waits for another thread.

`StyledText` lays out its text twice. The first pass answers SwiftUI's question about how large the view wants to be, so it wraps the frame tightly around the text. The second pass uses the width that the view really got, which can be larger. Without it, centered text would be centered in the tight frame and not in the view. This is why the size given to `onFrameReady` is as wide as the view.

## Long text

An article can have thousands of lines, so `TTextView` and `ScrollableText` share two ideas.

**The work is done in the background, in three steps:** typeset the text, break it into lines, and measure the area that each line covers. If a property changes in the meantime, the work is cancelled and started again. Results that arrive late are recognized by an ID and ignored. The steps are separate, so a change of the width does not typeset the text again.

**Only the lines near the screen exist as views.** An internal `LineLocator` finds the lines that are visible in a rectangle without going through all of them. It uses the *ink box* of each line, the area that its glyphs really cover. In a script like Nastaliq, letters often reach far above and below their line, and would be cut off otherwise. `TTextView` reuses its line views while you scroll, much like a table view reuses its cells.

When the layout of a `TTextView` changes, for example after a rotation, the view remembers the first visible character and scrolls back to it. The reader does not lose their place.

### Scrolling in SwiftUI

`ScrollableText` has no state object that you need to create. To scroll it from code, wrap it in a `ScrollableTextReader`, which works like SwiftUI's own `ScrollViewReader`:

```swift
ScrollableTextReader { proxy in
    ScrollableText(article)
        .typeface(typeface)
        .textSize(20)
        .onScrollChange { metrics in
            progress = metrics.offset / max(metrics.maxOffset, 1)
        }

    Button("Back to top") {
        proxy.scrollTo(offset: 0, animated: true)
    }
}
```

`proxy.scrollTo(codeUnitAt:)` scrolls to a position in the text. You can call it right away. If the text is not laid out yet, the command waits until it is.

On iOS 18 and later, the scroll offset comes from `onScrollGeometryChange`. Older systems use a `GeometryReader` with a preference instead. That older way no longer reports changes during a scroll on iOS 26, so it remains only as a fallback.

## Highlights, taps and links

Both SwiftUI views can color ranges of the text, such as search results:

```swift
StyledText("Find the word here")
    .highlights([TextHighlight(codeUnitRange: 9 ..< 13, color: .yellow)])
    .onTap { index in
        // The position of the character that was tapped, or nil outside the text.
    }
```

A highlight is painted behind the text and never causes a new layout. One range can need several rectangles: one for each line, and more where the direction of the text changes in the middle of the range.

Links are the business of the views that scroll. They come from the `.link` attribute of the text. `ScrollableText` opens a link that is tapped, unless you handle it with `onLinkTap`. `TTextView` asks its `textViewDelegate` first.

## Views inside a text

A `ViewAttachment` reserves room in the text of a `TTextView` and fills it with a real `UIView`: a video, a map, a button. It either stands on a line of its own (`.block`) or sits inside a line (`.inline`).

The view is made when its line comes near the screen, and dropped when the line is far away again. If the view should keep its state, return `true` from `retainWhenOffscreen`. A view that changes its size later calls `setNeedsResize()` on its attachment, which lays out the lines again without typesetting the text.

The same attachment can appear in two text views at once. A `UIView` can have only one superview, so each text view makes its own. `attachment.view` then refers to the one that was made last.

## The demo app

`Demo/Demo.xcodeproj` holds a SwiftUI app for iOS 16 and later, with the scheme `TehreerDemo`. It is a good place to see the API in use and to try out a change:

| Screen | What it shows |
|--------|---------------|
| `StyledTextScreen`, `ScrollableTextScreen` | The SwiftUI views |
| `VariableFontsScreen` | Variation axes, named styles and color palettes |
| `TypefaceInfoScreen`, `GlyphsScreen`, `GlyphInfoScreen` | What is inside a font |
| `ShapingScreen` | The glyphs that `ShapingEngine` picks for a text |
| `BidiScreen` | How the bidirectional algorithm divides a text into runs |

The code is divided into `Screens`, reusable `Components`, and `Support` for fonts and helpers. The texts and the licenses are in `Resources`, and the fonts in `Fonts`. Every screen and component ends with a `#Preview`, so you can work on one without running the app. The demo keeps the default colors of iOS.

There is no UIKit demo. `TLabel` and `TTextView` are covered by the tests in `Tests/Views`.
