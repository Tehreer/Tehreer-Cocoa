//
// Copyright (C) 2025-2026 Muhammad Tayyab Akram
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

import SwiftUI

@available(iOS 15.0, *)
public struct ScrollableText: View {
    static let targetID = "ScrollableText.target"

    private let coordinateSpaceName = UUID()
    private var properties: TextProperties
    private var scrollChangeHandler: ((TextScrollMetrics) -> Void)?
    private var tapHandler: ((Int?) -> Void)?
    private var linkHandler: ((URL, Range<Int>) -> Void)?

    @StateObject private var manager = LazyTextManager()
    @Environment(\.scrollableTextChannel) private var channel
    @State private var scrollHeight: CGFloat = .zero
    @State private var scrollTarget: CGFloat = .zero
    @State private var scrollOffsetY: CGFloat?

    public init(_ string: String) {
        properties = TextProperties(string: string)
    }

    public init(_ attributedString: NSAttributedString) {
        properties = TextProperties(attributedString: NSAttributedString(attributedString: attributedString))
    }

    public init(_ typesetter: Typesetter) {
        properties = TextProperties(typesetter: typesetter)
    }

    public var body: some View {
        // The handler is not published, so setting it here does not render the view again.
        let _ = manager.onScrollChange = scrollChangeHandler

        ScrollViewReader { proxy in
            ScrollView([.vertical], showsIndicators: true) {
                LazyText(
                    manager: manager,
                    properties: properties,
                    coordinateSpace: .named(coordinateSpaceName),
                    scrollTarget: scrollTarget,
                    scrollOffsetY: scrollOffsetY,
                    scrollHeight: $scrollHeight,
                    onTap: tapHandler,
                    onLinkTap: linkHandler ?? Self.openLink
                )
            }
            .coordinateSpace(name: coordinateSpaceName)
            .modifier(OffsetTracker(offset: $scrollOffsetY))
            .onAppear {
                register(proxy)
            }
        }
        .background(
            GeometryReader { geometry in
                Color.clear
                    .onAppear {
                        scrollHeight = geometry.size.height
                    }
                    .onChange(of: geometry.size.height) { newHeight in
                        scrollHeight = newHeight
                    }
            }
            .ignoresSafeArea(.all, edges: .vertical)
            .frame(width: .zero)
        )
    }

    /// Follows the offset of the scroll view where it is told by the scroll view itself.
    private struct OffsetTracker: ViewModifier {
        @Binding var offset: CGFloat?

        @ViewBuilder
        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                    return geometry.contentOffset.y + geometry.contentInsets.top
                } action: { _, newOffset in
                    offset = newOffset
                }
            } else {
                content
            }
        }
    }

    private static func openLink(_ url: URL, _ codeUnitRange: Range<Int>) {
        UIApplication.shared.open(url)
    }

    /// Connects the proxy of the reader around this view, and the manager, to the scroll view.
    private func register(_ proxy: ScrollViewProxy) {
        manager.scrollHandler = { offset, isAnimated in
            scroll(proxy, toOffset: offset, isAnimated: isAnimated)
        }

        channel?.handler = { command in
            switch command {
            case .offset(let offset, let isAnimated):
                scroll(proxy, toOffset: offset, isAnimated: isAnimated)
            case .codeUnit(let index, let isAnimated):
                manager.scroll(toCodeUnitAt: index, isAnimated: isAnimated)
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, toOffset offset: CGFloat, isAnimated: Bool) {
        scrollTarget = offset

        // The marker has to be at its new place before the proxy looks for it.
        DispatchQueue.main.async {
            if isAnimated {
                withAnimation {
                    proxy.scrollTo(Self.targetID, anchor: .top)
                }
            } else {
                proxy.scrollTo(Self.targetID, anchor: .top)
            }
        }
    }

    /// Sets what is called when the text is scrolled, the view is resized or the text is laid out,
    /// with how the text is scrolled. It is called for each frame of a scroll, so keep the work
    /// small, and keep what it stores out of the views that are costly to render.
    public func onScrollChange(_ handler: @escaping (TextScrollMetrics) -> Void) -> Self {
        var scrollableText = self
        scrollableText.scrollChangeHandler = handler
        return scrollableText
    }

    /// Sets the space between the edges of the view and the text. The text is laid out for the
    /// width that is left, and the padding scrolls with it.
    public func contentPadding(_ insets: EdgeInsets) -> Self {
        var scrollableText = self
        scrollableText.properties.contentInsets = insets
        return scrollableText
    }

    /// Sets the ranges to cover with a color, behind the text. They only repaint, the text is not
    /// laid out again.
    public func highlights(_ highlights: [TextHighlight]) -> Self {
        var scrollableText = self
        scrollableText.properties.highlights = highlights
        return scrollableText
    }

    /// Sets the color of the highlights that have none of their own.
    public func highlightColor(_ color: Color) -> Self {
        var scrollableText = self
        scrollableText.properties.highlightColor = color
        return scrollableText
    }

    /// Sets whether the links of the text, the `.link` attribute of an attributed string,
    /// respond to a tap.
    public func linkInteractionEnabled(_ enabled: Bool) -> Self {
        var scrollableText = self
        scrollableText.properties.isLinkInteractionEnabled = enabled
        return scrollableText
    }

    /// Sets what happens when a link is tapped, with its URL and the range of UTF-16 code units
    /// that it covers. It opens the URL by default.
    public func onLinkTap(
        _ handler: @escaping (_ url: URL, _ codeUnitRange: Range<Int>) -> Void
    ) -> Self {
        var scrollableText = self
        scrollableText.linkHandler = handler
        return scrollableText
    }

    /// Sets what happens when the text is tapped, with the index of the UTF-16 code unit
    /// under the finger, or `nil` if there is no character there.
    public func onTap(_ handler: @escaping (_ codeUnitIndex: Int?) -> Void) -> Self {
        var scrollableText = self
        scrollableText.tapHandler = handler
        return scrollableText
    }

    /// Sets the typeface in which the text is displayed.
    public func typeface(_ typeface: Typeface?) -> Self {
        var scrollableText = self
        scrollableText.properties.typeface = typeface
        return scrollableText
    }

    /// Sets the default size of the text.
    public func textSize(_ size: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.textSize = size
        return scrollableText
    }

    /// Sets the text alignment to apply on each line.
    public func textAlignment(_ alignment: TextAlignment) -> Self {
        var scrollableText = self
        scrollableText.properties.textAlignment = alignment
        return scrollableText
    }

    /// Sets the default color of the text.
    public func textColor(_ color: Color) -> Self {
        var scrollableText = self
        scrollableText.properties.textColor = color
        return scrollableText
    }

    /// Sets the extra spacing that is added after each text line. It is resolved before line
    /// height multiplier.
    public func extraLineSpacing(_ spacing: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.extraLineSpacing = spacing
        return scrollableText
    }

    /// Sets the height multiplier that is applied on each text line. It is resolved after extra
    /// line spacing. The additional spacing is adjusted in such a way that text remains in the
    /// middle of the line.
    public func lineHeightMultiplier(_ multiplier: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.lineHeightMultiplier = multiplier
        return scrollableText
    }

    /// Sets whether or not to justify the text lines.
    public func justificationEnabled(_ enabled: Bool) -> Self {
        var scrollableText = self
        scrollableText.properties.isJustificationEnabled = enabled
        return scrollableText
    }

    /// Sets the justification level which can range from `0.0` to `1.0`. A lower value increases
    /// the tightness between words while a higher value decreases it.
    public func justificationLevel(_ level: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.justificationLevel = level
        return scrollableText
    }

    /// Sets the color to display a separator line below each rendered text line.
    public func separatorColor(_ color: Color?) -> Self {
        var scrollableText = self
        scrollableText.properties.separatorColor = color
        return scrollableText
    }

    /// Sets the draw style, used for controlling how text should appear while drawing.
    public func drawStyle(_ style: Renderer.DrawStyle) -> Self {
        var scrollableText = self
        scrollableText.properties.drawStyle = style
        return scrollableText
    }

    /// Sets the stroke color for text.
    public func strokeColor(_ color: Color) -> Self {
        var scrollableText = self
        scrollableText.properties.strokeColor = color
        return scrollableText
    }

    /// Sets the stroke radius for text.
    public func strokeRadius(_ radius: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.strokeRadius = radius
        return scrollableText
    }

    /// Sets the stroke cap style which controls how the start and end of stroked lines and paths
    /// are treated.
    public func strokeCap(_ cap: Renderer.StrokeCap) -> Self {
        var scrollableText = self
        scrollableText.properties.strokeCap = cap
        return scrollableText
    }

    /// Sets the stroke join type.
    public func strokeJoin(_ join: Renderer.StrokeJoin) -> Self {
        var scrollableText = self
        scrollableText.properties.strokeJoin = join
        return scrollableText
    }

    /// Sets the stroke miter limit in pixels. This is used to control the behavior of miter joins
    /// when the joins angle is sharp.
    public func strokeMiter(_ miter: CGFloat) -> Self {
        var scrollableText = self
        scrollableText.properties.strokeMiter = miter
        return scrollableText
    }
}
