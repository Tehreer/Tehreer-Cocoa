//
// Copyright (C) 2026 Muhammad Tayyab Akram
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

import Testing
import UIKit
@testable import TehreerCocoa

/// A block view with a fixed height.
private final class FixedBlock: ViewAttachment, @unchecked Sendable {
    let fixedHeight: CGFloat
    private(set) var loadCount = 0

    init(height: CGFloat) {
        self.fixedHeight = height
        super.init()
    }

    override var height: CGFloat { fixedHeight }
    override var margins: UIEdgeInsets { UIEdgeInsets(top: 4.0, left: 0.0, bottom: 6.0, right: 0.0) }

    override func loadView() -> UIView {
        loadCount += 1

        let view = UIView()
        view.backgroundColor = .green
        return view
    }
}

/// A block view whose height is whatever its content asks for.
private final class WrappingBlock: ViewAttachment, @unchecked Sendable {
    var contentHeight: CGFloat
    var hides = true

    init(contentHeight: CGFloat) {
        self.contentHeight = contentHeight
        super.init()
    }

    override var hidesWhileResizing: Bool { hides }

    override func loadView() -> UIView {
        return UIView()
    }

    override func measure(forLayoutWidth layoutWidth: CGFloat, view: UIView) -> CGSize {
        return CGSize(width: layoutWidth, height: contentHeight)
    }
}

/// An inline view.
private final class InlineBox: ViewAttachment, @unchecked Sendable {
    override var placement: Placement { .inline }
    override var width: CGFloat { 40.0 }
    override var height: CGFloat { 50.0 }
    override var baselineOffset: CGFloat { 10.0 }

    override func loadView() -> UIView {
        return UIView()
    }
}

extension ViewTests {
    final class TTextViewAttachmentTests: TTextViewFixture {
        private func text(
            with attachment: ViewAttachment,
            before: Int = 6,
            after: Int = 6
        ) -> NSAttributedString {
            let result = NSMutableAttributedString(string: urduText(before) + "\n")

            let marker = NSMutableAttributedString(string: "\u{FFFC}")
            marker.addAttribute(
                .replacement,
                value: attachment,
                range: NSRange(location: 0, length: 1)
            )
            result.append(marker)

            result.append(NSAttributedString(string: "\n" + urduText(after)))

            return result
        }

        private func line(of attachment: ViewAttachment) -> ComposedLine? {
            return lines.first { line in
                line.runs.contains { $0.replacement === attachment }
            }
        }

        // MARK: - Block

        @Test
        func `a block view has a line of its own as tall as the view and its margins`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let blockLine = line(of: block)!

            #expect(blockLine.isBlock)
            expectClose(blockLine.height, 120.0 + 4.0 + 6.0, within: 0.5)
            #expect(blockLine.width >= textView.textFrame!.width - 0.5)

            // Only the view, and its newline, are on the line.
            let string = textView.textFrame!.string as NSString
            let text = string.substring(with: NSRange(blockLine.codeUnitRange))
            #expect(text.hasPrefix("\u{FFFC}"))
            #expect(text.trimmingCharacters(in: .whitespacesAndNewlines).count <= 1)
        }

        @Test func `the view of a block is as wide as the text without its margins`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let blockLine = line(of: block)!
            let view = block.view
            #expect(view != nil)

            expectClose(view!.frame.width, textView.textFrame!.width, within: 0.5)
            expectClose(view!.frame.height, 120.0, within: 0.5)
            expectClose(
                view!.frame.minY,
                (blockLine.origin.y - blockLine.ascent) + 4.0,
                within: 0.5
            )
            #expect(view!.superview === textView.container)
        }

        @Test
        func `a block is on its own line even when it would fit the line before`() async throws {
            let block = FixedBlock(height: 20.0)

            let result = NSMutableAttributedString(string: "ab ")
            let marker = NSMutableAttributedString(string: "\u{FFFC}")
            marker.addAttribute(.replacement, value: block, range: NSRange(location: 0, length: 1))
            result.append(marker)
            result.append(NSAttributedString(string: " cd"))

            textView.attributedText = result
            try await awaitFrame()

            #expect(lines.count == 3)
            #expect(lines[1].isBlock)
            #expect(!lines[0].isBlock)
            #expect(!lines[2].isBlock)
        }

        @Test func `the line spacing does not apply to a block`() async throws {
            textView.lineHeightMultiplier = 2.0
            textView.extraLineSpacing = 10.0

            let block = FixedBlock(height: 100.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            expectClose(line(of: block)!.height, 110.0, within: 0.5)
        }

        // MARK: - Measured height

        @Test func `the height of a wrapping block is what the view measured to`() async throws {
            let block = WrappingBlock(contentHeight: 90.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            expectClose(line(of: block)!.height, 90.0, within: 0.5)
            expectClose(block.view?.frame.height ?? 0.0, 90.0, within: 0.5)
        }

        @Test func `a resize request frames the text again with the new height`() async throws {
            let block = WrappingBlock(contentHeight: 90.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let oldFrame = textView.textFrame!
            block.contentHeight = 200.0
            block.setNeedsResize()

            try await wait("the reframe") {
                textView.textFrame != nil && textView.textFrame != oldFrame
            }
            try await spin(0.2)
            textView.layoutIfNeeded()

            expectClose(line(of: block)!.height, 200.0, within: 0.5)
            expectClose(block.view?.frame.height ?? 0.0, 200.0, within: 0.5)
            #expect(block.view?.isHidden == false)
        }

        @Test func `a resize to the same height does not frame the text again`() async throws {
            let block = WrappingBlock(contentHeight: 90.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let oldFrame = textView.textFrame!
            block.setNeedsResize()

            try await spin(0.5)

            // The same frame of Core, as an equal one could also come from a new layout.
            #expect(textView.textFrame?.core == oldFrame.core)
        }

        @Test
        func `the view is kept out of sight while it is resized unless the attachment says otherwise`() async throws {
            let block = WrappingBlock(contentHeight: 90.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let view = block.view!
            #expect(view.frame.intersects(textView.container.visibleRect))

            block.contentHeight = 150.0
            textView.container.attachmentResizeRequested(block)
            #expect(view.isHidden)

            // It is shown again once it is where the new frame has put it.
            try await wait("the view to show") { !view.isHidden && view.frame.height == 150.0 }

            // The other kind of attachment lets it be seen.
            let stayer = WrappingBlock(contentHeight: 90.0)
            stayer.hides = false
            textView.attributedText = text(with: stayer)
            try await awaitFrame()

            let stayerView = stayer.view!
            stayer.contentHeight = 150.0
            textView.container.attachmentResizeRequested(stayer)

            #expect(!stayerView.isHidden)
        }

        // MARK: - Inline

        @Test
        func `an inline view sits in the line and makes it taller than the text`() async throws {
            let box = InlineBox()

            let result = NSMutableAttributedString(string: "ab ")
            let marker = NSMutableAttributedString(string: "\u{FFFC}")
            marker.addAttribute(.replacement, value: box, range: NSRange(location: 0, length: 1))
            result.append(marker)
            result.append(NSAttributedString(string: " cd"))

            textView.attributedText = result
            try await awaitFrame()

            #expect(lines.count == 1)

            let textLine = lines[0]
            #expect(!textLine.isBlock)
            #expect(textLine.ascent >= 40.0 - 0.5)

            let view = box.view!
            expectClose(view.frame.width, 40.0, within: 0.5)
            expectClose(view.frame.height, 50.0, within: 0.5)

            // The bottom edge of the view is 10 points below the baseline.
            expectClose(view.frame.maxY, textLine.origin.y + 10.0, within: 0.5)
        }

        // MARK: - Placement of views

        @Test
        func `views far from the screen are dropped and made again when they come back`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block, before: 2, after: 80)
            try await awaitFrame()

            #expect(block.view != nil)
            #expect(block.loadCount == 1)

            textView.setContentOffset(
                CGPoint(x: 0.0, y: textView.contentSize.height - 480.0),
                animated: false
            )
            textView.layoutIfNeeded()

            #expect(block.view == nil)

            textView.setContentOffset(.zero, animated: false)
            textView.layoutIfNeeded()

            #expect(block.view != nil)
            #expect(block.loadCount == 2)
        }

        @Test
        func `the view prefetch distance makes the view before it is on the screen`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block, before: 40, after: 40)
            try await awaitFrame()

            let blockLine = line(of: block)!
            #expect(block.view == nil)

            textView.setContentOffset(
                CGPoint(x: 0.0, y: (blockLine.origin.y - blockLine.ascent) - 480.0 - 100.0),
                animated: false
            )
            textView.layoutIfNeeded()
            #expect(block.view == nil)

            textView.viewAttachmentPrefetchDistance = 200.0
            textView.setNeedsLayout()
            textView.layoutIfNeeded()
            #expect(block.view != nil)
        }

        @Test
        func `an attachment that retains its view keeps it far from the screen`() async throws {
            let block = RetainedBlock()
            textView.attributedText = text(with: block, before: 2, after: 80)
            try await awaitFrame()

            textView.setContentOffset(
                CGPoint(x: 0.0, y: textView.contentSize.height - 480.0),
                animated: false
            )
            textView.layoutIfNeeded()

            #expect(block.view != nil)
        }

        @Test
        func `the view of an attachment that is not in the new text is removed`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let view = block.view!
            #expect(view.superview === textView.container)

            try await show(urduText(10))

            #expect(block.view == nil)
            #expect(view.superview == nil)
        }

        @Test func `the view is kept while the text is framed again`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let view = block.view!
            let oldFrame = textView.textFrame!

            textView.extraLineSpacing = 6.0
            try await wait("the reframe") {
                textView.textFrame != nil && textView.textFrame != oldFrame
            }
            try await spin(0.2)
            textView.layoutIfNeeded()

            #expect(block.view === view)
            #expect(block.loadCount == 1)
        }

        // MARK: - Two text views

        /// Shows the text in a second text view, over the first one.
        private func showInAnother(_ text: NSAttributedString) async throws -> TTextView {
            let other = TTextView(frame: window.bounds)
            other.typeface = TTextViewFixture.typeface
            other.textSize = 24.0
            other.contentInsetAdjustmentBehavior = .never
            other.attributedText = text
            window.addSubview(other)

            try await wait("the frame of the other text view") {
                other.layoutIfNeeded()
                return other.container.subviews.contains { $0 is LineView }
            }
            try await spin(0.2)
            other.layoutIfNeeded()

            return other
        }

        private func blockViews(in textView: TTextView) -> [UIView] {
            return textView.container.subviews.filter { $0.backgroundColor == .green }
        }

        @Test func `an attachment has a view in each text view that shows it`() async throws {
            let block = FixedBlock(height: 120.0)
            let source = text(with: block)
            textView.attributedText = source
            try await awaitFrame()

            let other = try await showInAnother(source)

            #expect(blockViews(in: textView).count == 1)
            #expect(blockViews(in: other).count == 1)
            #expect(block.loadCount == 2)
            #expect(block.view === blockViews(in: other).first)
        }

        @Test
        func `a text view leaves the view that another one made for the attachment`() async throws {
            let block = FixedBlock(height: 120.0)
            let source = text(with: block)
            textView.attributedText = source
            try await awaitFrame()

            let other = try await showInAnother(source)
            try await show(urduText(10))

            #expect(blockViews(in: textView).isEmpty)
            #expect(blockViews(in: other).count == 1)
            #expect(block.view != nil)
            #expect(block.view === blockViews(in: other).first)
        }

        @Test
        func `a measured attachment has a view in each text view that shows it`() async throws {
            let block = WrappingBlock(contentHeight: 90.0)
            let source = text(with: block)
            textView.attributedText = source
            try await awaitFrame()

            let first = try #require(block.view)
            let other = try await showInAnother(source)
            let second = try #require(block.view)

            #expect(first.superview === textView.container)
            #expect(second.superview === other.container)
        }

        // MARK: - Geometry

        @Test func `the rect of a view attachment is the room of its view`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let rect = textView.rects(for: block).first!

            #expect(rect == block.view!.frame)
        }

        @Test func `touches reach the view of a block and not the lines under it`() async throws {
            let block = FixedBlock(height: 120.0)
            textView.attributedText = text(with: block)
            try await awaitFrame()

            let view = block.view!
            let center = CGPoint(x: view.frame.midX, y: view.frame.midY)

            #expect(textView.hitTest(center, with: nil) === view)

            // Scrolling the lines about does not bring them over the view.
            textView.setContentOffset(CGPoint(x: 0.0, y: 5.0), animated: false)
            textView.layoutIfNeeded()

            let moved = CGPoint(x: view.frame.midX, y: view.frame.midY)
            #expect(textView.hitTest(moved, with: nil) === view)
        }

        @Test func `text under the view of a block is inert`() async throws {
            let block = FixedBlock(height: 120.0)
            let source = NSMutableAttributedString(attributedString: text(with: block))
            source.addAttribute(
                .link,
                value: URL(string: "https://example.com")!,
                range: NSRange(location: 0, length: source.length)
            )

            textView.attributedText = source
            try await awaitFrame()

            let center = CGPoint(x: block.view!.frame.midX, y: block.view!.frame.midY)
            #expect(textView.container.interactionTarget(at: center) == nil)
        }
    }
}

private final class RetainedBlock: ViewAttachment, @unchecked Sendable {
    override var height: CGFloat { 100.0 }
    override var retainWhenOffscreen: Bool { true }

    override func loadView() -> UIView {
        return UIView()
    }
}
