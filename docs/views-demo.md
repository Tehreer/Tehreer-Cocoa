# SwiftUI views and demo

Read this before working on the SwiftUI views or the demo app. Repo rules are in `AGENTS.md`; the text and layout APIs the views use are in [text-layout.md](text-layout.md).

- `StyledText` and `ScrollableText` expose no state objects. Both take `.highlights([TextHighlight])` and `.highlightColor`, and callbacks: `.onTap`, `.onTouch` and `.onFrameReady` (styled), `.onScrollChange { TextScrollMetrics }` and `.onLinkTap` (scrollable). `ScrollableText` also has `.contentPadding` and `.linkInteractionEnabled`. Programmatic scrolling goes through `ScrollableTextReader { proxy in … }` with `proxy.scrollTo(offset:)` / `proxy.scrollTo(codeUnitAt:)` (a command before the layout waits for it), like `ScrollViewReader`. The frame queries are shared in `ComposedFrame+Queries.swift`; the rects of a range have one rect for each separate piece of a line, not one for each glyph run.
- `StyledTextManager` lays the text out twice: fitted to its width to find the size of the view (`determineFrameSize`), then as wide as the view (`updateTextFrame`), so that the lines are aligned in all of it. The size that `.onFrameReady` reports is therefore as wide as the view.
- A `TTextView` keeps the views that it made for the `ViewAttachment`s in `TextContainer.attachedViews`. The same attachment can be shown by several text views, so `attachment.view` is only the last one that was made, and a container clears it only if the view is its own.
- The scroll offset is read with `onScrollGeometryChange` on iOS 18+; the preference/GeometryReader path does not update during scrolling on iOS 26 and stays only as the fallback. `scrollTo` uses layout frames, never `.offset`.
- `Typesetter` editing batches do not nest (precondition).
- The demo (`Demo/Demo.xcodeproj`, scheme `TehreerDemo`) is SwiftUI only (iOS 16, NavigationStack); the UIKit demo was removed to match Android.
- Demo layout: `Demo/Screens/` (one file per screen), `Components/` (one file per reusable view), `Support/` (fonts, helpers), `Resources/`. Every screen and component ends with a `#Preview`. Colors are the iOS defaults: no tint or accent override.
