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

private final class Box: TextReplacement {
    var ascent: CGFloat { 20.0 }
    var descent: CGFloat { 0.0 }
    var leading: CGFloat { 0.0 }
    var width: CGFloat { 30.0 }

    func draw(in context: CGContext) {}
}

private class RecordingDelegate: TTextViewDelegate {
    var urls: [URL] = []

    func textView(
        _ textView: TTextView,
        shouldInteractWith url: URL,
        in codeUnitRange: Range<Int>
    ) -> Bool {
        urls.append(url)
        return false
    }
}

extension ViewTests {
    final class TTextViewTests: TTextViewFixture {
        // MARK: - Positions

        @Test
        func `index of code unit finds the nearest line above and below the text`() async throws {
            textView.contentInset = UIEdgeInsets(top: 100.0, left: 0.0, bottom: 60.0, right: 0.0)
            try await show(urduText(20))

            let first = lines.first!
            let last = lines.last!

            let above = textView.indexOfCodeUnit(at: CGPoint(
                x: center(of: first).x,
                y: (first.origin.y - first.ascent) - 50.0
            ))
            #expect(above != nil)
            #expect(first.codeUnitRange.contains(above!))

            let below = textView.indexOfCodeUnit(at: CGPoint(
                x: center(of: last).x,
                y: (last.origin.y + last.descent + last.leading) + 50.0
            ))
            #expect(below != nil)
            #expect(last.codeUnitRange.contains(below!))
        }

        @Test func `index of code unit is nil beside the text of a line`() async throws {
            try await show(urduText(20) + "\nابجد")

            let last = lines.last!
            #expect(last.width < textView.bounds.width - 40.0)

            let y = center(of: last).y
            let leftGap = CGPoint(
                x: last.origin.x > 20.0 ? 2.0 : (last.origin.x + last.width) + 5.0,
                y: y
            )

            #expect(textView.indexOfCodeUnit(at: leftGap) == nil)
            #expect(textView.indexOfCodeUnit(at: center(of: last)) != nil)
        }

        @Test func `index of code unit at the end of a line is its last character`() async throws {
            // The last character is a pair of code units, and the text flows from left to right.
            textView.textAlignment = .left
            try await show("abc \u{1F44D}")

            let line = lines.first!
            let y = center(of: line).y

            #expect(line.codeUnitRange == 0 ..< 6)
            #expect(textView.indexOfCodeUnit(at: CGPoint(
                x: line.origin.x + line.width - 0.01,
                y: y
            )) == 4)
            #expect(textView.indexOfCodeUnit(at: CGPoint(x: line.origin.x + 0.01, y: y)) == 0)
        }

        @Test func `index of code unit under position is nil outside the lines`() async throws {
            textView.contentInset = UIEdgeInsets(top: 100.0, left: 0.0, bottom: 0.0, right: 0.0)
            try await show(urduText(20))

            let first = lines.first!
            let middle = center(of: first)

            #expect(textView.container.indexOfCodeUnitUnderPosition(middle) != nil)

            let above = CGPoint(x: middle.x, y: (first.origin.y - first.ascent) - 20.0)
            #expect(textView.container.indexOfCodeUnitUnderPosition(above) == nil)
        }

        @Test func `index of code unit without text is nil`() {
            #expect(textView.indexOfCodeUnit(at: CGPoint(x: 10.0, y: 10.0)) == nil)
            #expect(textView.firstVisibleCodeUnitIndex == nil)
        }

        // MARK: - Geometry

        @Test
        func `selection rects of a range within a line is one rect inside the line`() async throws {
            try await show(urduText(20))

            let line = lines[1]
            let range = line.codeUnitRange.lowerBound + 2 ..< line.codeUnitRange.lowerBound + 8
            let rects = textView.selectionRects(forCodeUnitRange: range)

            #expect(rects.count == 1)
            expectClose(rects[0].minY, (line.origin.y - line.ascent), within: 0.5)
            expectClose(rects[0].height, line.height, within: 0.5)
            #expect(rects[0].minX >= line.origin.x - 0.5)
            #expect(rects[0].maxX <= (line.origin.x + line.width) + 0.5)
        }

        @Test
        func `selection rects of a range over lines has one rect for each line`() async throws {
            try await show(urduText(20))

            let start = lines[1].codeUnitRange.lowerBound + 3
            let end = lines[3].codeUnitRange.lowerBound + 3
            let rects = textView.selectionRects(forCodeUnitRange: start ..< end)

            #expect(rects.count == 3)

            // The lines in between are covered entirely.
            expectClose(rects[1].minX, 0.0, within: 0.5)
            expectClose(rects[1].maxX, textView.textFrame!.width, within: 0.5)
        }

        @Test func `selection rects outside the frame are empty`() async throws {
            try await show("abc")

            #expect(textView.selectionRects(forCodeUnitRange: 100 ..< 120).isEmpty)
        }

        @Test func `rects for a replacement are the box it draws in`() async throws {
            let box = Box()
            let text = NSMutableAttributedString(string: "ab \u{FFFC} cd")
            text.addAttribute(.replacement, value: box, range: NSRange(location: 3, length: 1))

            textView.attributedText = text
            try await awaitFrame()

            let rects = textView.rects(for: box)

            #expect(rects.count == 1)
            expectClose(rects[0].width, 30.0, within: 0.5)
            #expect(textView.boundingRect(for: box) == rects[0])
            #expect(textView.boundingRect(for: Box()) == nil)
        }

        // MARK: - Scroll position

        @Test func `a new text starts at the top`() async throws {
            try await show(urduText(60))

            textView.setContentOffset(CGPoint(x: 0.0, y: 800.0), animated: false)
            try await spin()

            textView.text = urduText(61)
            try await wait("the new text") {
                textView.contentOffset.y == 0.0 && textView.textFrame != nil && !lines.isEmpty
            }

            expectClose(textView.contentOffset.y, 0.0, within: 0.5)
            #expect(textView.firstVisibleCodeUnitIndex == 0)
        }

        @Test func `scroll to code unit puts its line at the top`() async throws {
            try await show(urduText(60))

            let target = lines[20]
            textView.scrollToCodeUnit(at: target.codeUnitRange.lowerBound + 3, animated: false)
            textView.layoutIfNeeded()

            expectClose(textView.contentOffset.y, (target.origin.y - target.ascent), within: 0.5)
            #expect(textView.firstVisibleCodeUnitIndex == target.codeUnitRange.lowerBound)
        }

        @Test func `scrolling to the first visible index stays where it is`() async throws {
            try await show(urduText(60))

            textView.setContentOffset(CGPoint(x: 0.0, y: 777.0), animated: false)
            textView.layoutIfNeeded()

            let first = textView.firstVisibleCodeUnitIndex!
            let before = textView.contentOffset.y

            textView.scrollToCodeUnit(at: first, animated: false)
            textView.layoutIfNeeded()

            #expect(textView.firstVisibleCodeUnitIndex == first)
            #expect(textView.contentOffset.y <= before + 0.5)
        }

        @Test func `scroll requested before the text is framed is done when it is`() async throws {
            textView.text = urduText(60)
            textView.scrollToCodeUnit(at: 1200, animated: false)

            try await awaitFrame()
            try await wait("the scroll") { textView.contentOffset.y > 0.0 }

            let first = textView.firstVisibleCodeUnitIndex!
            let line = lines.first { $0.codeUnitRange.contains(1200) }!

            #expect(first == line.codeUnitRange.lowerBound)
        }

        @Test func `reframing keeps what is on the screen`() async throws {
            try await show(urduText(60))

            textView.scrollToCodeUnit(at: lines[30].codeUnitRange.lowerBound, animated: false)
            textView.layoutIfNeeded()
            let before = textView.firstVisibleCodeUnitIndex!

            let oldFrame = textView.textFrame!
            textView.textSize = 28.0

            try await wait("the reframe") {
                textView.textFrame != nil && textView.textFrame != oldFrame
            }
            try await spin(0.2)
            textView.layoutIfNeeded()

            let after = textView.firstVisibleCodeUnitIndex!
            let line = lines.first { $0.codeUnitRange.contains(before) }!

            #expect(
                abs(line.codeUnitRange.lowerBound - after) <= line.codeUnitRange.count,
                "\(before) was on the screen, \(after) is now"
            )
            #expect(textView.contentOffset.y > 0.0)
        }

        @Test func `the old lines stay while the new frame is being made`() async throws {
            try await show(urduText(60))

            let oldViews = textView.container.subviews.compactMap { $0 as? LineView }
            #expect(!oldViews.isEmpty)

            textView.extraLineSpacing = 4.0

            // Nothing is torn down by the request itself.
            #expect(textView.container.subviews.contains { $0 is LineView })
            #expect(textView.container.displayedFrame != nil)
        }

        // MARK: - Culling

        @Test func `only the lines near the screen have views`() async throws {
            try await show(urduText(200))

            let lineCount = lines.count
            #expect(lineCount > 200)

            for offset in [0.0, 500.0, 2000.0, textView.contentSize.height - 480.0] {
                textView.setContentOffset(CGPoint(x: 0.0, y: offset), animated: false)
                textView.layoutIfNeeded()

                let visible = textView.container.subviews
                    .compactMap { $0 as? LineView }
                    .filter { $0.frame.intersects(textView.container.visibleRect) }
                let expected = lines.filter {
                    ($0.origin.y + $0.descent + $0.leading) > offset
                        && ($0.origin.y - $0.ascent) < offset + 480.0
                }

                #expect(visible.count >= expected.count - 1, "at \(offset)")
                #expect(textView.container.subviews.count < 60)
            }
        }

        // MARK: - Links

        @Test func `a link is found under its text and not beside it`() async throws {
            let text = NSMutableAttributedString(string: urduText(2))
            let url = URL(string: "https://example.com")!
            let range = NSRange(location: 5, length: 12)
            text.addAttribute(.link, value: url, range: range)

            textView.attributedText = text
            try await awaitFrame()

            let rect = textView.selectionRects(forCodeUnitRange: 5 ..< 17).first!
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let target = textView.container.interactionTarget(at: center)

            guard case .link(let found, let foundRange)? = target else {
                Issue.record("There is no link at \(rect)")
                return
            }

            #expect(found == url)
            #expect(foundRange == 5 ..< 17)

            // Away from the link, and in the gap of a short line.
            let away = CGPoint(x: textView.bounds.width - 1.0, y: -50.0)
            let gap = CGPoint(x: rect.midX, y: rect.maxY + 200.0)
            #expect(textView.container.interactionTarget(at: away) == nil)
            #expect(textView.container.interactionTarget(at: gap) == nil)
        }

        @Test func `a link of a given typesetter is found`() async throws {
            let url = URL(string: "https://example.com")!
            var typesetter = Typesetter(
                string: urduText(2),
                defaultAttributes: [.typeface(TTextViewFixture.typeface), .typeSize(16.0)]
            )
            typesetter.setAttribute(.link(url), in: 5 ..< 17)

            textView.typesetter = typesetter
            try await awaitFrame()

            let rect = textView.selectionRects(forCodeUnitRange: 5 ..< 17).first!
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let target = textView.container.interactionTarget(at: center)

            guard case .link(let found, let foundRange)? = target else {
                Issue.record("There is no link at \(rect)")
                return
            }

            #expect(found == url)
            #expect(foundRange == 5 ..< 17)
        }

        @Test func `a link is found on the trailing half of its last character`() async throws {
            let text = NSMutableAttributedString(string: urduText(2))
            text.addAttribute(
                .link,
                value: URL(string: "https://example.com")!,
                range: NSRange(location: 5, length: 12)
            )

            textView.attributedText = text
            try await awaitFrame()

            let last = textView.selectionRects(forCodeUnitRange: 16 ..< 17).first!
            let first = textView.selectionRects(forCodeUnitRange: 5 ..< 6).first!

            for rect in [last, first] {
                for fraction in [CGFloat(0.1), 0.5, 0.9] {
                    let point = CGPoint(x: rect.minX + rect.width * fraction, y: rect.midY)

                    guard case .link? = textView.container.interactionTarget(at: point) else {
                        Issue.record("There is no link at \(point) in \(rect)")
                        return
                    }
                }
            }
        }

        @Test func `links are inert when link interaction is turned off`() async throws {
            let text = NSMutableAttributedString(string: urduText(2))
            text.addAttribute(
                .link,
                value: URL(string: "https://example.com")!,
                range: NSRange(location: 5, length: 12)
            )

            textView.attributedText = text
            try await awaitFrame()

            let rect = textView.selectionRects(forCodeUnitRange: 5 ..< 17).first!
            let point = CGPoint(x: rect.midX, y: rect.midY)

            #expect(textView.container.interactionTarget(at: point) != nil)

            textView.isLinkInteractionEnabled = false
            #expect(textView.container.interactionTarget(at: point) == nil)
        }

        @Test func `a replacement is an interaction target and overrides a link`() async throws {
            let box = Box()
            let text = NSMutableAttributedString(string: "ab \u{FFFC} cd")
            text.addAttribute(.replacement, value: box, range: NSRange(location: 3, length: 1))
            text.addAttribute(
                .link,
                value: URL(string: "https://example.com")!,
                range: NSRange(location: 0, length: text.length)
            )

            textView.attributedText = text
            try await awaitFrame()

            let rect = textView.rects(for: box).first!

            let center = CGPoint(x: rect.midX, y: rect.midY)
            let target = textView.container.interactionTarget(at: center)

            guard case .replacement(let found, _)? = target else {
                Issue.record("The replacement is not a target")
                return
            }

            #expect(found === box)
        }

        @Test func `pressing a link highlights it and clearing removes it`() async throws {
            let text = NSMutableAttributedString(string: urduText(2))
            text.addAttribute(
                .link,
                value: URL(string: "https://example.com")!,
                range: NSRange(location: 5, length: 12)
            )

            textView.attributedText = text
            try await awaitFrame()

            let target = InteractionTarget.link(URL(string: "https://example.com")!, 5 ..< 17)

            textView.container.highlight(target)
            #expect(textView.container.highlightView.path != nil)
            #expect(!textView.container.highlightView.path!.isEmpty)

            textView.container.clearHighlight()
            #expect(textView.container.highlightView.path == nil)
        }
    }
}
