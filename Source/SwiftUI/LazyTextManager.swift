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
import UIKit

private typealias LayoutID = UUID

@available(iOS 13.0, *)
private struct TextContext: Sendable {
    let layoutID: LayoutID
    let renderScale: CGFloat
    let layoutWidth: CGFloat
    let string: String?
    // The string is immutable, since it is copied when the context is made, and is only read.
    nonisolated(unsafe) let attributedString: NSAttributedString?
    let typeface: Typeface?
    let textSize: CGFloat
    let textAlignment: TextAlignment
    let textColor: UIColor
    let extraLineSpacing: CGFloat
    let lineHeightMultiplier: CGFloat
    let isJustificationEnabled: Bool
    let justificationLevel: CGFloat

    let typesetter: Typesetter?

    init(
        layoutID: UUID,
        renderScale: CGFloat,
        layoutWidth: CGFloat,
        string: String?,
        attributedString: NSAttributedString?,
        typesetter: Typesetter?,
        typeface: Typeface?,
        textSize: CGFloat,
        textAlignment: TextAlignment,
        textColor: UIColor,
        extraLineSpacing: CGFloat,
        lineHeightMultiplier: CGFloat,
        isJustificationEnabled: Bool,
        justificationLevel: CGFloat
    ) {
        self.layoutID = layoutID
        self.renderScale = renderScale
        self.layoutWidth = layoutWidth
        self.string = string
        self.attributedString = attributedString?.copy() as? NSAttributedString
        self.typesetter = typesetter
        self.typeface = typeface
        self.textSize = textSize
        self.textAlignment = textAlignment
        self.textColor = textColor
        self.extraLineSpacing = extraLineSpacing
        self.lineHeightMultiplier = lineHeightMultiplier
        self.isJustificationEnabled = isJustificationEnabled
        self.justificationLevel = justificationLevel
    }

    private func typesetterParams() -> (attributedString: NSAttributedString, defaultAttributes: [Attribute])? {
        guard typesetter == nil else {
            return nil
        }

        if let string {
           if let typeface, !string.isEmpty {
               return (NSAttributedString(string: string), [.typeface(typeface), .typeSize(textSize)])
           }
        } else if let attributedString {
           if let typeface, !attributedString.string.isEmpty {
               return (attributedString, [.typeface(typeface), .typeSize(textSize)])
           }
        }

        return nil
    }

    func performTypesetting() async -> Typesetter? {
        guard let params = typesetterParams() else { return nil }

        return Typesetter(
            text: params.attributedString,
            defaultAttributes: params.defaultAttributes
        )
    }

    private func makeFrameResolver(typesetter: Typesetter) -> FrameResolver {
        let resolver = FrameResolver()
        resolver.typesetter = typesetter
        resolver.frameWidth = layoutWidth
        resolver.frameHeight = .greatestFiniteMagnitude
        resolver.fitsHorizontally = false
        resolver.fitsVertically = true
        resolver.textAlignment = textAlignment
        resolver.extraLineSpacing = extraLineSpacing
        resolver.lineHeightMultiplier = lineHeightMultiplier
        resolver.isJustificationEnabled = isJustificationEnabled
        resolver.justificationLevel = justificationLevel
        return resolver
    }

    func resolveTextFrame(typesetter: Typesetter?) async -> ComposedFrame? {
        guard let typesetter else { return nil }
        guard layoutWidth > .zero else { return nil }

        let resolver = makeFrameResolver(typesetter: typesetter)
        let string = typesetter.string

        return resolver.makeFrame(characterRange: string.startIndex ..< string.endIndex)
    }

    private func makeBoxRenderer() -> Renderer {
        let renderer = Renderer()
        renderer.renderScale = renderScale
        renderer.foregroundColor = textColor
        return renderer
    }

    func makeLineLocator(of textFrame: ComposedFrame?) async -> LineLocator? {
        return textFrame.flatMap { LineLocator(frame: $0, renderer: makeBoxRenderer()) }
    }
}

@available(iOS 15.0, *)
final class LazyTextManager: ObservableObject {
    let renderer = Renderer()
    private var properties = TextProperties()

    private(set) var scrollOffset: CGPoint = .zero
    private(set) var scrollWidth: CGFloat = .zero
    private(set) var scrollHeight: CGFloat = .zero

    /// Called whenever the scroll offset, the size of the view or the text changes.
    var onScrollChange: ((TextScrollMetrics) -> Void)?

    /// Scrolls the view to an offset, which is set by the view that owns the scroll view.
    var scrollHandler: ((CGFloat, Bool) -> Void)?

    private var pendingScroll: (index: Int, isAnimated: Bool)?

    private(set) var typesetter: Typesetter?
    @Published private(set) var textFrame: ComposedFrame?
    @Published private(set) var visibleIndices: [Int] = []

    private var lineLocator: LineLocator?
    private var foundLines: [Int] = []

    private var layoutTask: Task<Void, Never>?
    private var layoutID = LayoutID()

    @MainActor
    func setupProperties(_ initialProperties: TextProperties) {
        if initialProperties != properties {
            updateProperties(initialProperties)
        }
    }

    @MainActor
    func updateProperties(_ newProperties: TextProperties) {
        let isLayoutChanged = newProperties.needsLayout(comparedTo: properties)

        // The text is shaped again when what the typesetter is made from has changed.
        if newProperties.string != properties.string
            || newProperties.attributedString != properties.attributedString
            || newProperties.typeface !== properties.typeface
            || newProperties.textSize != properties.textSize {
            typesetter = nil
        }

        properties = newProperties
        updateRenderer()

        if isLayoutChanged || textFrame == nil {
            performTextLayout()
        } else {
            // The highlights and the links only repaint.
            objectWillChange.send()
        }
    }

    /// The width in which the lines are laid out, which is what is left of the view after the
    /// horizontal insets.
    var layoutWidth: CGFloat {
        let insets = properties.contentInsets

        return max(scrollWidth - insets.leading - insets.trailing, .zero)
    }

    /// The height of the content, which is the height of the text with the vertical insets.
    var contentHeight: CGFloat {
        let insets = properties.contentInsets
        let textHeight = textFrame?.height.rounded(.up) ?? .zero

        return textHeight + insets.top + insets.bottom
    }

    @MainActor
    func updateScrollOffset(_ newOffset: CGPoint) {
        if newOffset != scrollOffset {
            scrollOffset = newOffset
            updateVisibleIndices()
            notifyScrollChange()
        }
    }

    @MainActor
    func updateScrollWidth(_ newWidth: CGFloat) {
        if newWidth != scrollWidth {
            let oldLayoutWidth = layoutWidth

            scrollWidth = newWidth
            if layoutWidth != oldLayoutWidth || textFrame == nil {
                performTextLayout()
            }
        }
    }

    @MainActor
    func updateScrollHeight(_ newHeight: CGFloat) {
        if newHeight != scrollHeight {
            scrollHeight = newHeight
            updateVisibleIndices()
            notifyScrollChange()
        }
    }

    @MainActor
    private func updateRenderer() {
        renderer.renderScale = UIScreen.main.scale
        renderer.drawStyle = properties.drawStyle
        renderer.foregroundColor = UIColor(properties.textColor)
        renderer.strokeColor = UIColor(properties.strokeColor)
        renderer.strokeRadius = properties.strokeRadius
        renderer.strokeCap = properties.strokeCap
        renderer.strokeJoin = properties.strokeJoin
        renderer.strokeMiter = properties.strokeMiter
    }

    /// The box of a line in the coordinates of the text frame, which is empty until the locator of
    /// the lines is ready.
    func lineBox(at lineIndex: Int) -> CGRect {
        guard let lineLocator, lineIndex < lineLocator.lineCount else {
            return .zero
        }

        return lineLocator.box(ofLineAt: lineIndex)
    }

    @MainActor
    private func updateVisibleIndices() {
        guard let lineLocator else {
            visibleIndices = []
            return
        }

        let insets = properties.contentInsets
        let visibleRect = CGRect(
            x: -scrollOffset.x - insets.leading,
            y: -scrollOffset.y - insets.top,
            width: scrollWidth,
            height: scrollHeight
        )

        lineLocator.findLines(in: visibleRect, into: &foundLines)
        foundLines.sort()

        if visibleIndices != foundLines {
            visibleIndices = foundLines
        }
    }

    @MainActor
    private func performTextLayout() {
        layoutID = LayoutID()

        let context = TextContext(
            layoutID: layoutID,
            renderScale: UIScreen.main.scale,
            layoutWidth: layoutWidth,
            string: properties.string,
            attributedString: properties.attributedString,
            typesetter: typesetter ?? properties.typesetter,
            typeface: properties.typeface,
            textSize: properties.textSize,
            textAlignment: properties.textAlignment,
            textColor: UIColor(properties.textColor),
            extraLineSpacing: properties.extraLineSpacing,
            lineHeightMultiplier: properties.lineHeightMultiplier,
            isJustificationEnabled: properties.isJustificationEnabled,
            justificationLevel: properties.justificationLevel
        )

        layoutTask?.cancel()
        layoutTask = Task {
            var typesetter = context.typesetter
            if typesetter == nil {
                typesetter = await context.performTypesetting()
                updateTypesetter(typesetter, forLayout: context.layoutID)
            }
            if Task.isCancelled { return }

            let textFrame = await context.resolveTextFrame(typesetter: typesetter)
            updateTextFrame(textFrame, forLayout: context.layoutID)
            if Task.isCancelled { return }

            let lineLocator = await context.makeLineLocator(of: textFrame)
            updateLineLocator(lineLocator, forLayout: context.layoutID)
        }
    }

    @MainActor
    private func updateTypesetter(_ newTypesetter: Typesetter?, forLayout layoutID: LayoutID) {
        guard layoutID == self.layoutID else { return }
        typesetter = newTypesetter
    }

    @MainActor
    private func updateTextFrame(_ newFrame: ComposedFrame?, forLayout layoutID: LayoutID) {
        guard layoutID == self.layoutID else { return }

        textFrame = newFrame
        lineLocator = nil
        updateVisibleIndices()
        notifyScrollChange()

        if let pendingScroll {
            self.pendingScroll = nil
            scroll(toCodeUnitAt: pendingScroll.index, isAnimated: pendingScroll.isAnimated)
        }
    }

    @MainActor
    private func updateLineLocator(_ newLocator: LineLocator?, forLayout layoutID: LayoutID) {
        guard layoutID == self.layoutID else { return }

        lineLocator = newLocator
        updateVisibleIndices()
        notifyScrollChange()
    }

    /// Scrolls so that the line that has a code unit is at the top of the view. It waits for the
    /// layout if there is none yet, and does nothing for a code unit that is not in the text.
    @MainActor
    func scroll(toCodeUnitAt index: Int, isAnimated: Bool) {
        if let textFrame {
            if textFrame.codeUnitRange.contains(index) {
                let line = textFrame.lines[textFrame.indexOfLine(forCodeUnitAt: index)]
                let offset = properties.contentInsets.top + line.origin.y - line.ascent

                scrollHandler?(max(offset, .zero), isAnimated)
            }
        } else {
            pendingScroll = (index, isAnimated)
        }
    }

    /// The index of the first code unit that is visible, or `nil` while there is no text.
    private var firstVisibleCodeUnitIndex: Int? {
        guard let textFrame, let lineLocator, !textFrame.lines.isEmpty else {
            return nil
        }

        let lines = textFrame.lines
        let top = -scrollOffset.y - properties.contentInsets.top
        let lineIndex = lineLocator.indexOfFirstLine(below: top) ?? lines.count - 1

        return lines[min(max(lineIndex, 0), lines.count - 1)].codeUnitRange.lowerBound
    }

    @MainActor
    private func notifyScrollChange() {
        onScrollChange?(
            TextScrollMetrics(
                offset: -scrollOffset.y,
                viewportHeight: scrollHeight,
                contentHeight: contentHeight,
                firstVisibleCodeUnitIndex: firstVisibleCodeUnitIndex
            )
        )
    }

    /// The rectangles of the highlights that fall in a line, with their colors, in the coordinates
    /// of the text frame.
    func highlightRects(at lineIndex: Int) -> [(rect: CGRect, color: Color)] {
        var rects: [(rect: CGRect, color: Color)] = []

        if let textFrame, !properties.highlights.isEmpty, lineIndex < textFrame.lines.count {
            let line = textFrame.lines[lineIndex]
            let lineRange = line.codeUnitRange

            for highlight in properties.highlights {
                let range = highlight.codeUnitRange
                let color = highlight.color ?? properties.highlightColor

                if range.lowerBound < lineRange.upperBound && range.upperBound > lineRange.lowerBound {
                    for rect in line.selectionRects(forCodeUnitRange: range) {
                        rects.append((rect, color))
                    }
                }
            }
        }

        return rects
    }

    /// Finds the link at a code unit, if the text has one there.
    func link(atCodeUnit index: Int) -> (url: URL, codeUnitRange: Range<Int>)? {
        // A typesetter that was given has the links itself. One that is made here is not ready until
        // `typesetter` is set, and its links are those of the string.
        let source = properties.typesetter?.attributedString
            ?? (typesetter == nil ? nil : properties.attributedString)

        guard let attributedString = source, index >= 0, index < attributedString.length else {
            return nil
        }

        var linkTarget: (url: URL, codeUnitRange: Range<Int>)?
        var effectiveRange = NSRange()
        let value = attributedString.attribute(
            .link,
            at: index,
            longestEffectiveRange: &effectiveRange,
            in: NSRange(location: 0, length: attributedString.length)
        )

        if let url = (value as? URL) ?? (value as? String).flatMap({ URL(string: $0) }) {
            linkTarget = (url, effectiveRange.location ..< NSMaxRange(effectiveRange))
        }

        return linkTarget
    }

    /// Handles a tap at a point of the content, which is the origin of the scroll content view.
    ///
    /// - Returns: The index of the code unit under the point, if there is one.
    func codeUnitIndex(atContentPoint point: CGPoint) -> Int? {
        let insets = properties.contentInsets

        return textFrame?.indexOfCodeUnit(
            at: CGPoint(x: point.x - insets.leading, y: point.y - insets.top)
        )
    }

    var isLinkInteractionEnabled: Bool {
        return properties.isLinkInteractionEnabled
    }
}
