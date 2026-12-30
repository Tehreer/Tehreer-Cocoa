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

import Foundation
import SwiftUI

@available(iOS 15.0, *)
public struct StyledText: View {
    @StateObject private var manager: StyledTextManager

    private var properties: TextProperties
    private var highlights: [TextHighlight] = []
    private var highlightColor = Color(red: 0.2, green: 0.71, blue: 0.9, opacity: 0.4)
    private var tapHandler: ((Int?) -> Void)?
    private var touchHandler: ((Int?) -> Void)?
    private var frameHandler: ((_ lineCount: Int, _ size: CGSize) -> Void)?

    public init(_ string: String) {
        let textManager = StyledTextManager()
        properties = TextProperties(string: string)
        textManager.setupProperties(properties)

        _manager = StateObject(wrappedValue: textManager)
    }

    public init(_ attributedString: NSAttributedString) {
        let textManager = StyledTextManager()
        properties = TextProperties(attributedString: NSAttributedString(attributedString: attributedString))
        textManager.setupProperties(properties)

        _manager = StateObject(wrappedValue: textManager)
    }

    public init(_ typesetter: Typesetter) {
        let textManager = StyledTextManager()
        properties = TextProperties(typesetter: typesetter)
        textManager.setupProperties(properties)

        _manager = StateObject(wrappedValue: textManager)
    }

    public var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                StyledTextLayout(manager: manager, revision: manager.geometryID) {
                    canvas
                }
            } else {
                StyledTextSizer(manager: manager)
                    .allowsHitTesting(false)
                    .overlay {
                        canvas
                    }
            }
        }
        .background(
            GeometryReader { geometry in
                Color.clear
                    .onAppear {
                        manager.refreshLayout(forSize: geometry.size)
                    }
                    .onChange(of: geometry.size) { newSize in
                        manager.refreshLayout(forSize: newSize)
                    }
            }
            .id(manager.geometryID)
        )
        .onAppear {
            // The background's `onAppear` above runs first, laying out the properties captured at
            // `init`, before any modifier (typeface, size) was applied. Refresh so the final
            // ones are laid out even if the geometry never changes again (fixed-size frames).
            manager.updateProperties(properties)
        }
        .onChange(of: properties) { newProperties in
            manager.updateProperties(newProperties)
        }
        .onChange(of: manager.frameRevision) { _ in
            frameDidChange()
        }
    }

    private func frameDidChange() {
        let textFrame = manager.textFrame

        if let textFrame {
            frameHandler?(
                textFrame.lines.count,
                CGSize(width: textFrame.width, height: textFrame.height)
            )
        }
    }

    @ViewBuilder
    private var canvas: some View {
        Canvas { graphicsContext, size in
            if let textFrame = manager.textFrame {
                for highlight in highlights {
                    let color = highlight.color ?? highlightColor

                    for rect in textFrame.selectionRects(forCodeUnitRange: highlight.codeUnitRange) {
                        graphicsContext.fill(Path(rect), with: .color(color))
                    }
                }

                graphicsContext.withCGContext { context in
                    context.interpolationQuality = .none
                    context.setShouldAntialias(false)
                    context.setBlendMode(.normal)

                    textFrame.draw(with: manager.renderer, in: context, at: .zero)
                }
            }
        }
        .overlay {
            if tapHandler != nil || touchHandler != nil {
                TapLocator(
                    onTap: { point in
                        tapHandler?(manager.textFrame?.indexOfCodeUnit(at: point))
                    },
                    onTouch: touchHandler.map { handler in
                        { point in
                            handler(point.flatMap { manager.textFrame?.indexOfCodeUnit(at: $0) })
                        }
                    }
                )
            }
        }
    }

    /// Sets the ranges to cover with a color, behind the text. They only repaint, the text is not
    /// laid out again.
    public func highlights(_ highlights: [TextHighlight]) -> StyledText {
        var styledText = self
        styledText.highlights = highlights
        return styledText
    }

    /// Sets the color of the highlights that have none of their own.
    public func highlightColor(_ color: Color) -> StyledText {
        var styledText = self
        styledText.highlightColor = color
        return styledText
    }

    /// Sets what happens when the text is tapped, with the index of the UTF-16 code unit
    /// under the finger, or `nil` if there is no character there.
    public func onTap(_ handler: @escaping (_ codeUnitIndex: Int?) -> Void) -> StyledText {
        var styledText = self
        styledText.tapHandler = handler
        return styledText
    }

    /// Sets what happens while the text is touched. It is called with the index of the UTF-16
    /// code unit under the finger when the finger goes down, and with `nil` when it goes away or
    /// the touch is cancelled. The index is also `nil` if there is no character under the finger.
    public func onTouch(_ handler: @escaping (_ codeUnitIndex: Int?) -> Void) -> StyledText {
        var styledText = self
        styledText.touchHandler = handler
        return styledText
    }

    /// Sets what is called each time the text has been laid out for its size, with the number of
    /// lines and the size that they take.
    public func onFrameReady(_ handler: @escaping (_ lineCount: Int, _ size: CGSize) -> Void) -> StyledText {
        var styledText = self
        styledText.frameHandler = handler
        return styledText
    }

    /// Sets the typeface in which the text is displayed.
    public func typeface(_ typeface: Typeface?) -> Self {
        var styledText = self
        styledText.properties.typeface = typeface
        return styledText
    }

    /// Sets the default size of the text.
    public func textSize(_ size: CGFloat) -> Self {
        var styledText = self
        styledText.properties.textSize = size
        return styledText
    }

    /// Sets the text alignment to apply on each line.
    public func textAlignment(_ textAlignment: TextAlignment) -> StyledText {
        var styledText = self
        styledText.properties.textAlignment = textAlignment
        return styledText
    }

    /// Sets the color of the text.
    public func textColor(_ textColor: Color) -> StyledText {
        var styledText = self
        styledText.properties.textColor = textColor
        return styledText
    }

    /// Sets the truncation mode that should be used on the last line of the text in case of
    /// overflow.
    public func truncationMode(_ truncationMode: BreakMode) -> StyledText {
        var styledText = self
        styledText.properties.truncationMode = truncationMode
        return styledText
    }

    /// Sets the truncation place for the last line of the text. It takes effect only when the
    /// truncation is enabled.
    public func truncationPlace(_ truncationPlace: TruncationPlace) -> StyledText {
        var styledText = self
        styledText.properties.truncationPlace = truncationPlace
        return styledText
    }

    /// Sets whether or not to truncate the last line of the text in case of overflow.
    public func truncationEnabled(_ enabled: Bool) -> StyledText {
        var styledText = self
        styledText.properties.isTruncationEnabled = enabled
        return styledText
    }

    /// Sets the maximum number of lines to use for rendering text.
    public func maxLines(_ maxLines: Int?) -> StyledText {
        var styledText = self
        styledText.properties.maxLines = maxLines
        return styledText
    }

    /// Sets the extra spacing that is added after each text line. It is resolved before line
    /// height multiplier.
    public func extraLineSpacing(_ extraLineSpacing: CGFloat) -> StyledText {
        var styledText = self
        styledText.properties.extraLineSpacing = extraLineSpacing
        return styledText
    }

    /// Sets the height multiplier that is applied on each text line. It is resolved after extra
    /// line spacing. The additional spacing is adjusted in such a way that text remains in the
    /// middle of the line.
    public func lineHeightMultiplier(_ lineHeightMultiplier: CGFloat) -> StyledText {
        var styledText = self
        styledText.properties.lineHeightMultiplier = lineHeightMultiplier
        return styledText
    }

    /// Sets the draw style, used for controlling how text should appear while drawing.
    public func drawStyle(_ drawStyle: Renderer.DrawStyle) -> StyledText {
        var styledText = self
        styledText.properties.drawStyle = drawStyle
        return styledText
    }

    /// Sets the stroke color for text.
    public func strokeColor(_ strokeColor: Color) -> StyledText {
        var styledText = self
        styledText.properties.strokeColor = strokeColor
        return styledText
    }

    /// Sets the stroke radius for text.
    public func strokeRadius(_ strokeRadius: CGFloat) -> StyledText {
        var styledText = self
        styledText.properties.strokeRadius = strokeRadius
        return styledText
    }

    /// Sets the stroke cap style which controls how the start and end of stroked lines and paths
    /// are treated.
    public func strokeCap(_ strokeCap: Renderer.StrokeCap) -> StyledText {
        var styledText = self
        styledText.properties.strokeCap = strokeCap
        return styledText
    }

    /// Sets the stroke join type.
    public func strokeJoin(_ strokeJoin: Renderer.StrokeJoin) -> StyledText {
        var styledText = self
        styledText.properties.strokeJoin = strokeJoin
        return styledText
    }

    /// Sets the stroke miter limit in pixels. This is used to control the behavior of miter joins
    /// when the joins angle is sharp.
    public func strokeMiter(_ strokeMiter: CGFloat) -> StyledText {
        var styledText = self
        styledText.properties.strokeMiter = strokeMiter
        return styledText
    }
}
