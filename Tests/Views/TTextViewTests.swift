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
        inCodeUnitRange codeUnitRange: Range<Int>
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
            // Given
            textView.contentInset = UIEdgeInsets(top: 100.0, left: 0.0, bottom: 60.0, right: 0.0)
            try await show(urduText(20))

            let first = lines.first!
            let last = lines.last!

            // When
            let above = textView.indexOfCodeUnit(at: CGPoint(
                x: center(of: first).x,
                y: (first.origin.y - first.ascent) - 50.0
            ))
            let below = textView.indexOfCodeUnit(at: CGPoint(
                x: center(of: last).x,
                y: (last.origin.y + last.descent + last.leading) + 50.0
            ))

            // Then
            #expect(above != nil)
            #expect(first.codeUnitRange.contains(above!))

            #expect(below != nil)
            #expect(last.codeUnitRange.contains(below!))
        }

        @Test func `index of code unit is nil beside the text of a line`() async throws {
            // Given
            try await show(urduText(20) + "\nابجد")

            let last = lines.last!
            try #require(last.width < textView.bounds.width - 40.0)

            let leftGap = CGPoint(
                x: last.origin.x > 20.0 ? 2.0 : (last.origin.x + last.width) + 5.0,
                y: center(of: last).y
            )

            // When
            let beside = textView.indexOfCodeUnit(at: leftGap)
            let inside = textView.indexOfCodeUnit(at: center(of: last))

            // Then
            #expect(beside == nil)
            #expect(inside != nil)
        }

        @Test func `index of code unit at the end of a line is its last character`() async throws {
            // Given
            // The last character is a pair of code units, and the text flows from left to right.
            textView.textAlignment = .left
            try await show("abc \u{1F44D}")

            let line = lines.first!
            let y = center(of: line).y
            try #require(line.codeUnitRange == 0 ..< 6)

            // When
            let atEnd = textView.indexOfCodeUnit(at: CGPoint(
                x: line.origin.x + line.width - 0.01,
                y: y
            ))
            let atStart = textView.indexOfCodeUnit(at: CGPoint(x: line.origin.x + 0.01, y: y))

            // Then
            #expect(atEnd == 4)
            #expect(atStart == 0)
        }

        @Test func `index of code unit under position is nil outside the lines`() async throws {
            // Given
            textView.contentInset = UIEdgeInsets(top: 100.0, left: 0.0, bottom: 0.0, right: 0.0)
            try await show(urduText(20))

            let first = lines.first!
            let middle = center(of: first)
            let above = CGPoint(x: middle.x, y: (first.origin.y - first.ascent) - 20.0)

            // When
            let inside = textView.container.indexOfCodeUnitUnderPosition(middle)
            let outside = textView.container.indexOfCodeUnitUnderPosition(above)

            // Then
            #expect(inside != nil)
            #expect(outside == nil)
        }

        @Test func `index of code unit without text is nil`() {
            // Given
            let point = CGPoint(x: 10.0, y: 10.0)

            // When
            let index = textView.indexOfCodeUnit(at: point)
            let firstVisible = textView.firstVisibleCodeUnitIndex

            // Then
            #expect(index == nil)
            #expect(firstVisible == nil)
        }

        // MARK: - Geometry

        @Test
        func `selection rects of a range within a line is one rect inside the line`() async throws {
            // Given
            try await show(urduText(20))

            let line = lines[1]
            let range = line.codeUnitRange.lowerBound + 2 ..< line.codeUnitRange.lowerBound + 8

            // When
            let rects = textView.selectionRects(forCodeUnitRange: range)

            // Then
            #expect(rects.count == 1)
            expectClose(rects[0].minY, (line.origin.y - line.ascent), within: 0.5)
            expectClose(rects[0].height, line.height, within: 0.5)
            #expect(rects[0].minX >= line.origin.x - 0.5)
            #expect(rects[0].maxX <= (line.origin.x + line.width) + 0.5)
        }

        @Test
        func `selection rects of a range over lines has one rect for each line`() async throws {
            // Given
            try await show(urduText(20))

            let start = lines[1].codeUnitRange.lowerBound + 3
            let end = lines[3].codeUnitRange.lowerBound + 3

            // When
            let rects = textView.selectionRects(forCodeUnitRange: start ..< end)

            // Then
            #expect(rects.count == 3)

            // The lines in between are covered entirely.
            expectClose(rects[1].minX, 0.0, within: 0.5)
            expectClose(rects[1].maxX, textView.textFrame!.width, within: 0.5)
        }

        @Test func `selection rects outside the frame are empty`() async throws {
            // Given
            try await show("abc")

            // When
            let rects = textView.selectionRects(forCodeUnitRange: 100 ..< 120)

            // Then
            #expect(rects.isEmpty)
        }

        @Test func `rects for a replacement are the box it draws in`() async throws {
            // Given
            let box = Box()
            let text = NSMutableAttributedString(string: "ab \u{FFFC} cd")
            text.addAttribute(.replacement, value: box, range: NSRange(location: 3, length: 1))

            textView.attributedText = text
            try await awaitFrame()

            // When
            let rects = textView.rects(for: box)
            let boundingRect = textView.boundingRect(for: box)
            let ofAnother = textView.boundingRect(for: Box())

            // Then
            #expect(rects.count == 1)
            expectClose(rects[0].width, 30.0, within: 0.5)
            #expect(boundingRect == rects[0])
            #expect(ofAnother == nil)
        }

        // MARK: - Scroll position

        @Test func `a new text starts at the top`() async throws {
            // Given
            try await show(urduText(60))

            textView.setContentOffset(CGPoint(x: 0.0, y: 800.0), animated: false)
            try await spin()

            // When
            textView.text = urduText(61)
            try await wait("the new text") {
                textView.contentOffset.y == 0.0 && textView.textFrame != nil && !lines.isEmpty
            }

            // Then
            expectClose(textView.contentOffset.y, 0.0, within: 0.5)
            #expect(textView.firstVisibleCodeUnitIndex == 0)
        }

        @Test func `scroll to code unit puts its line at the top`() async throws {
            // Given
            try await show(urduText(60))

            let target = lines[20]

            // When
            textView.scrollToCodeUnit(at: target.codeUnitRange.lowerBound + 3, animated: false)
            textView.layoutIfNeeded()

            // Then
            expectClose(textView.contentOffset.y, (target.origin.y - target.ascent), within: 0.5)
            #expect(textView.firstVisibleCodeUnitIndex == target.codeUnitRange.lowerBound)
        }

        @Test func `scrolling to the first visible index stays where it is`() async throws {
            // Given
            try await show(urduText(60))

            textView.setContentOffset(CGPoint(x: 0.0, y: 777.0), animated: false)
            textView.layoutIfNeeded()

            let first = textView.firstVisibleCodeUnitIndex!
            let before = textView.contentOffset.y

            // When
            textView.scrollToCodeUnit(at: first, animated: false)
            textView.layoutIfNeeded()

            // Then
            #expect(textView.firstVisibleCodeUnitIndex == first)
            #expect(textView.contentOffset.y <= before + 0.5)
        }

        @Test func `scroll requested before the text is framed is done when it is`() async throws {
            // Given
            textView.text = urduText(60)

            // When
            textView.scrollToCodeUnit(at: 1200, animated: false)

            try await awaitFrame()
            try await wait("the scroll") { textView.contentOffset.y > 0.0 }

            // Then
            let first = textView.firstVisibleCodeUnitIndex!
            let line = lines.first { $0.codeUnitRange.contains(1200) }!

            #expect(first == line.codeUnitRange.lowerBound)
        }

        @Test func `reframing keeps what is on the screen`() async throws {
            // Given
            try await show(urduText(60))

            textView.scrollToCodeUnit(at: lines[30].codeUnitRange.lowerBound, animated: false)
            textView.layoutIfNeeded()
            let before = textView.firstVisibleCodeUnitIndex!
            let oldFrame = textView.textFrame!

            // When
            textView.textSize = 28.0

            try await wait("the reframe") {
                textView.textFrame != nil && textView.textFrame != oldFrame
            }
            try await spin(0.2)
            textView.layoutIfNeeded()

            // Then
            let after = textView.firstVisibleCodeUnitIndex!
            let line = lines.first { $0.codeUnitRange.contains(before) }!

            #expect(
                abs(line.codeUnitRange.lowerBound - after) <= line.codeUnitRange.count,
                "\(before) was on the screen, \(after) is now"
            )
            #expect(textView.contentOffset.y > 0.0)
        }

        @Test func `the old lines stay while the new frame is being made`() async throws {
            // Given
            try await show(urduText(60))

            let oldViews = textView.container.subviews.compactMap { $0 as? LineView }
            try #require(!oldViews.isEmpty)

            // When
            textView.extraLineSpacing = 4.0

            // Then
            // Nothing is torn down by the request itself.
            #expect(textView.container.subviews.contains { $0 is LineView })
            #expect(textView.container.displayedFrame != nil)
        }

        // MARK: - Culling

        @Test func `only the lines near the screen have views`() async throws {
            // Given
            try await show(urduText(200))

            let lineCount = lines.count
            try #require(lineCount > 200)

            for offset in [0.0, 500.0, 2000.0, textView.contentSize.height - 480.0] {
                // When
                textView.setContentOffset(CGPoint(x: 0.0, y: offset), animated: false)
                textView.layoutIfNeeded()

                // Then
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

        /// Shows a text with a link in the code units from 5 to 17, and returns the rect of the
        /// link.
        private func showLink(_ url: URL) async throws -> CGRect {
            let text = NSMutableAttributedString(string: urduText(2))
            text.addAttribute(.link, value: url, range: NSRange(location: 5, length: 12))

            textView.attributedText = text
            try await awaitFrame()

            return try #require(textView.selectionRects(forCodeUnitRange: 5 ..< 17).first)
        }

        @Test func `a link is found under its text`() async throws {
            // Given
            let url = URL(string: "https://example.com")!
            let rect = try await showLink(url)
            let center = CGPoint(x: rect.midX, y: rect.midY)

            // When
            let target = textView.container.interactionTarget(at: center)

            // Then
            guard case .link(let found, let foundRange)? = target else {
                Issue.record("There is no link at \(rect)")
                return
            }

            #expect(found == url)
            #expect(foundRange == 5 ..< 17)
        }

        @Test func `a link is not found beside its text`() async throws {
            // Given
            let rect = try await showLink(URL(string: "https://example.com")!)

            // Away from the link, and in the gap of a short line.
            let away = CGPoint(x: textView.bounds.width - 1.0, y: -50.0)
            let gap = CGPoint(x: rect.midX, y: rect.maxY + 200.0)

            // When
            let awayTarget = textView.container.interactionTarget(at: away)
            let gapTarget = textView.container.interactionTarget(at: gap)

            // Then
            #expect(awayTarget == nil)
            #expect(gapTarget == nil)
        }

        @Test func `a link of a given typesetter is found`() async throws {
            // Given
            let url = URL(string: "https://example.com")!
            var typesetter = Typesetter(
                string: urduText(2),
                defaultAttributes: [.typeface(TTextViewFixture.typeface), .typeSize(16.0)]
            )
            typesetter.setAttribute(.link(url), inCodeUnitRange: 5 ..< 17)

            textView.typesetter = typesetter
            try await awaitFrame()

            let rect = textView.selectionRects(forCodeUnitRange: 5 ..< 17).first!
            let center = CGPoint(x: rect.midX, y: rect.midY)

            // When
            let target = textView.container.interactionTarget(at: center)

            // Then
            guard case .link(let found, let foundRange)? = target else {
                Issue.record("There is no link at \(rect)")
                return
            }

            #expect(found == url)
            #expect(foundRange == 5 ..< 17)
        }

        @Test func `a link is found on the trailing half of its last character`() async throws {
            // Given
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

                    // When
                    let target = textView.container.interactionTarget(at: point)

                    // Then
                    guard case .link? = target else {
                        Issue.record("There is no link at \(point) in \(rect)")
                        return
                    }
                }
            }
        }

        @Test func `links are inert when link interaction is turned off`() async throws {
            // Given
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
            try #require(textView.container.interactionTarget(at: point) != nil)

            // When
            textView.isLinkInteractionEnabled = false

            // Then
            #expect(textView.container.interactionTarget(at: point) == nil)
        }

        @Test func `a replacement is an interaction target and overrides a link`() async throws {
            // Given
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

            // When
            let target = textView.container.interactionTarget(at: center)

            // Then
            guard case .replacement(let found, _)? = target else {
                Issue.record("The replacement is not a target")
                return
            }

            #expect(found === box)
        }

        @Test func `pressing a link highlights it`() async throws {
            // Given
            let url = URL(string: "https://example.com")!
            _ = try await showLink(url)

            // When
            textView.container.highlight(.link(url, 5 ..< 17))

            // Then
            let path = try #require(textView.container.highlightView.path)
            #expect(!path.isEmpty)
        }

        @Test func `clearing the highlight of a link removes it`() async throws {
            // Given
            let url = URL(string: "https://example.com")!
            _ = try await showLink(url)
            textView.container.highlight(.link(url, 5 ..< 17))
            try #require(textView.container.highlightView.path != nil)

            // When
            textView.container.clearHighlight()

            // Then
            #expect(textView.container.highlightView.path == nil)
        }
    }
}
