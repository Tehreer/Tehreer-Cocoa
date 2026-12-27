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

struct ComposedFrameQueriesTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    private func makeFrame() throws -> ComposedFrame {
        let text = NSAttributedString(string: String(repeating: "abc ", count: 20))
        let resolver = FrameResolver()
        resolver.typesetter = Typesetter(
            text: text,
            defaultAttributes: [.typeface(typeface), .typeSize(20.0)]
        )
        resolver.frameWidth = 150.0
        resolver.frameHeight = 100_000.0

        return try #require(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
    }

    @Test func `frame is a value that outlives the resolver`() throws {
        // The resolver and the typesetter that it was given are gone when the frame is used.
        let frame = try makeFrame()
        let copy = frame

        #expect(frame == copy)
        try #expect(frame == makeFrame())

        // The copies make and share the lines, even when they are first asked on many threads.
        let lineCount = frame.lines.count
        let fresh = try makeFrame()
        let failures = FailureCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = fresh
            let lines = local.lines

            failures.record(
                lines.count == lineCount
                    && lines[0].codeUnitRange.lowerBound == 0
                    && local.indexOfLine(forCodeUnitAt: 0) == 0
            )
        }

        #expect(failures.value == 0)
    }

    private func makeFrame(
        _ string: String,
        width: CGFloat = 150.0,
        adding attributes: [NSAttributedString.Key: Any] = [:]
    ) throws -> ComposedFrame {
        let text = NSMutableAttributedString(string: string)
        text.addAttributes(attributes, range: NSRange(location: 0, length: min(3, text.length)))

        let resolver = FrameResolver()
        resolver.typesetter = Typesetter(
            text: text,
            defaultAttributes: [.typeface(typeface), .typeSize(20.0)]
        )
        resolver.frameWidth = width
        resolver.frameHeight = 100_000.0

        return try #require(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
    }

    @Test func `equality is by content`() throws {
        let string = String(repeating: "abc ", count: 20)
        let frame = try makeFrame(string)
        let same = try makeFrame(string)

        // Frames, lines and runs that are resolved separately from the same input are equal.
        #expect(frame == same)
        #expect(Array(frame.lines) == Array(same.lines))
        #expect(Array(frame.lines[0].runs) == Array(same.lines[0].runs))
        #expect(frame.lines[0] != frame.lines[1])

        // The width of the frame, the text, and the looks of a part of it make a difference.
        try #expect(frame != makeFrame(string, width: 200.0))
        try #expect(frame != makeFrame(string + "abc"))

        let looks: [[NSAttributedString.Key: Any]] = [
            [.typeSize: CGFloat(21.0)],
            [.foregroundColor: UIColor.red],
            [.backgroundColor: UIColor.red],
            [.underlineStyle: NSUnderlineStyle.single.rawValue],
            [.strikethroughStyle: NSUnderlineStyle.single.rawValue],
        ]

        for attributes in looks {
            let changed = try makeFrame(string, adding: attributes)

            #expect(frame != changed, "\(attributes.keys)")
            #expect(frame.lines[0] != changed.lines[0], "\(attributes.keys)")
            #expect(frame.lines[0].runs[0] != changed.lines[0].runs[0], "\(attributes.keys)")
        }
    }

    @Test func `selection rects follow the lines`() throws {
        let frame = try makeFrame()
        #expect(frame.lines.count > 2)

        let rects = frame.selectionRects(forCodeUnitRange: 0 ..< 80)
        #expect(rects.count >= frame.lines.count)
        #expect(frame.selectionRects(forCodeUnitRange: 5 ..< 5).isEmpty)

        let first = try #require(rects.first)
        expectClose(first.minY, frame.lines[0].origin.y - frame.lines[0].ascent, within: 0.01)
    }

    @Test func `selection rects leave out the trailing whitespace`() throws {
        let frame = try makeFrame()
        let rects = frame.selectionRects(forCodeUnitRange: 0 ..< 80)

        // The lines break at spaces, so each of them but the last hangs one out of its margin.
        for line in frame.lines.dropLast() {
            #expect(line.trailingWhitespaceExtent > 0.0)

            let visibleEdge = line.origin.x + line.width - line.trailingWhitespaceExtent
            let lineRects = rects.filter { abs($0.minY - (line.origin.y - line.ascent)) < 0.01 }

            expectClose(lineRects.map(\.maxX).max() ?? 0.0, visibleEdge, within: 0.01)
        }
    }

    @Test func `runs that touch are in one selection rect`() throws {
        // The first three letters have a size of their own, which makes them another run.
        let frame = try makeFrame("abcabc", adding: [.typeSize: CGFloat(24.0)])
        let line = frame.lines[0]
        let edges = line.visualEdges(forCodeUnitRange: 1 ..< 5)
        #expect(edges.count == 4)

        let rects = frame.selectionRects(forCodeUnitRange: 1 ..< 5)
        #expect(rects.count == 1)

        let rect = try #require(rects.first)
        expectClose(rect.minX, line.origin.x + edges[0], within: 0.01)
        expectClose(rect.maxX, line.origin.x + edges[3], within: 0.01)
        expectClose(rect.height, line.height, within: 0.01)
    }

    @Test func `pieces that are apart have their own selection rects`() throws {
        // The paragraph is from right to left, so 'c' is between the selected pieces.
        let frame = try makeFrame("\u{0627}\u{0628} abc")
        #expect(frame.lines.count == 1)

        let rects = frame.selectionRects(forCodeUnitRange: 1 ..< 5)
        #expect(rects.count == 2)

        let first = try #require(rects.first)
        let last = try #require(rects.last)
        #expect(first.maxX < last.minX)
    }

    @Test func `index of code unit hits the start of cluster`() throws {
        let frame = try makeFrame()
        let line = frame.lines[0]
        let point = CGPoint(x: line.origin.x + 1.0, y: line.origin.y - line.ascent / 2.0)

        #expect(frame.indexOfCodeUnit(at: point) == 0)
    }

    @Test func `version is defined by Core`() {
        #expect(!TehreerCore.version.isEmpty)
        #expect(TehreerCore.version.contains("."))
    }
}
