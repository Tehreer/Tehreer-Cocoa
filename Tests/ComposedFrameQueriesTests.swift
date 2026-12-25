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


import XCTest
@testable import TehreerCocoa

final class ComposedFrameQueriesTests: XCTestCase {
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

        return try XCTUnwrap(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
    }

    func testFrameIsAValueThatOutlivesTheResolver() throws {
        // The resolver and the typesetter that it was given are gone when the frame is used.
        let frame = try makeFrame()
        let copy = frame

        XCTAssertEqual(frame, copy)
        XCTAssertEqual(frame, try makeFrame())

        // The copies make and share the lines, even when they are first asked on many threads.
        let lineCount = frame.lines.count
        let fresh = try makeFrame()
        let failures = FrameCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = fresh
            let lines = local.lines

            failures.record(
                lines.count == lineCount
                    && lines[0].codeUnitRange.lowerBound == 0
                    && local.indexOfLine(forCodeUnitAt: 0) == 0
            )
        }

        XCTAssertEqual(failures.value, 0)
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

        return try XCTUnwrap(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
    }

    func testEqualityIsByContent() throws {
        let string = String(repeating: "abc ", count: 20)
        let frame = try makeFrame(string)
        let same = try makeFrame(string)

        // Frames, lines and runs that are resolved separately from the same input are equal.
        XCTAssertEqual(frame, same)
        XCTAssertEqual(Array(frame.lines), Array(same.lines))
        XCTAssertEqual(Array(frame.lines[0].runs), Array(same.lines[0].runs))
        XCTAssertNotEqual(frame.lines[0], frame.lines[1])

        // The width of the frame, the text, and the looks of a part of it make a difference.
        XCTAssertNotEqual(frame, try makeFrame(string, width: 200.0))
        XCTAssertNotEqual(frame, try makeFrame(string + "abc"))

        let looks: [[NSAttributedString.Key: Any]] = [
            [.typeSize: CGFloat(21.0)],
            [.foregroundColor: UIColor.red],
            [.backgroundColor: UIColor.red],
            [.underlineStyle: NSUnderlineStyle.single.rawValue],
            [.strikethroughStyle: NSUnderlineStyle.single.rawValue],
        ]

        for attributes in looks {
            let changed = try makeFrame(string, adding: attributes)

            XCTAssertNotEqual(frame, changed, "\(attributes.keys)")
            XCTAssertNotEqual(frame.lines[0], changed.lines[0], "\(attributes.keys)")
            XCTAssertNotEqual(frame.lines[0].runs[0], changed.lines[0].runs[0], "\(attributes.keys)")
        }
    }

    func testSelectionRectsFollowTheLines() throws {
        let frame = try makeFrame()
        XCTAssertGreaterThan(frame.lines.count, 2)

        let rects = frame.selectionRects(forCodeUnitRange: 0 ..< 80)
        XCTAssertGreaterThanOrEqual(rects.count, frame.lines.count)
        XCTAssertTrue(frame.selectionRects(forCodeUnitRange: 5 ..< 5).isEmpty)

        let first = try XCTUnwrap(rects.first)
        XCTAssertEqual(first.minY, frame.lines[0].origin.y - frame.lines[0].ascent, accuracy: 0.01)
    }

    func testSelectionRectsLeaveOutTheTrailingWhitespace() throws {
        let frame = try makeFrame()
        let rects = frame.selectionRects(forCodeUnitRange: 0 ..< 80)

        // The lines break at spaces, so each of them but the last hangs one out of its margin.
        for line in frame.lines.dropLast() {
            XCTAssertGreaterThan(line.trailingWhitespaceExtent, 0.0)

            let visibleEdge = line.origin.x + line.width - line.trailingWhitespaceExtent
            let lineRects = rects.filter { abs($0.minY - (line.origin.y - line.ascent)) < 0.01 }

            XCTAssertEqual(lineRects.map(\.maxX).max() ?? 0.0, visibleEdge, accuracy: 0.01)
        }
    }

    func testIndexOfCodeUnitHitsTheStartOfCluster() throws {
        let frame = try makeFrame()
        let line = frame.lines[0]
        let point = CGPoint(x: line.origin.x + 1.0, y: line.origin.y - line.ascent / 2.0)

        XCTAssertEqual(frame.indexOfCodeUnit(at: point), 0)
    }

    func testVersionIsDefinedByCore() {
        XCTAssertFalse(TehreerCore.version.isEmpty)
        XCTAssertTrue(TehreerCore.version.contains("."))
    }
}

/// Counts the results that went wrong, from any thread.
private final class FrameCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }

        return count
    }

    func record(_ isRight: Bool) {
        lock.lock()
        count += isRight ? 0 : 1
        lock.unlock()
    }
}
