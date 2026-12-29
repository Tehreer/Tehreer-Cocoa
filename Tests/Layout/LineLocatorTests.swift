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

struct LineLocatorTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    private func makeFrame() throws -> ComposedFrame {
        let text = NSAttributedString(string: String(repeating: "abc ", count: 60))
        let resolver = FrameResolver()
        resolver.typesetter = Typesetter(
            text: text,
            defaultAttributes: [.typeface(typeface), .typeSize(20.0)]
        )
        resolver.frameWidth = 150.0
        resolver.frameHeight = 100_000.0

        return try #require(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
    }

    private func lines(_ locator: LineLocator, in rect: CGRect) -> [Int] {
        var indexes: [Int] = []
        locator.findLines(in: rect, into: &indexes)

        return indexes
    }

    private func makeRenderer() -> Renderer {
        let renderer = Renderer()
        renderer.typeface = typeface
        renderer.typeSize = 20.0

        return renderer
    }

    @Test func `boxes cover the lines`() throws {
        // Given
        let frame = try makeFrame()

        // When
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))

        // Then
        #expect(locator.lineCount == frame.lines.count)
        #expect(locator.lineCount > 5)

        for (index, line) in frame.lines.enumerated() {
            let box = locator.box(ofLineAt: index)

            #expect(box.minY <= (line.origin.y - line.ascent))
            #expect(box.maxY >= (line.origin.y + line.descent + line.leading))
            #expect(box == box.integral)
        }
    }

    @Test func `lines match a scan of all boxes`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))
        let boxes = (0 ..< locator.lineCount).map { locator.box(ofLineAt: $0) }

        for top in stride(from: -50.0, to: frame.height, by: 37.0) {
            let rect = CGRect(x: 0.0, y: top, width: 150.0, height: 90.0)
            let expected = boxes.indices.filter { boxes[$0].intersects(rect) }

            // When
            let found = lines(locator, in: rect)

            // Then
            #expect(found.sorted() == expected, "at \(top)")
        }
    }

    @Test func `no lines are found below the frame`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))

        // When
        let found = lines(locator, in: CGRect(x: 0.0, y: 1.0e7, width: 10.0, height: 10.0))

        // Then
        #expect(found.isEmpty)
    }

    @Test func `all lines are found in the whole frame`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))

        // When
        let found = lines(locator, in: CGRect(x: 0.0, y: 0.0, width: 150.0, height: frame.height))

        // Then
        #expect(found.count == locator.lineCount)
    }

    @Test func `found lines reuse the array`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))
        let whole = CGRect(x: 0.0, y: 0.0, width: 150.0, height: frame.height)
        let top = CGRect(x: 0.0, y: 0.0, width: 150.0, height: 30.0)

        var indexes: [Int] = []
        locator.findLines(in: whole, into: &indexes)
        let capacity = indexes.capacity

        // When
        locator.findLines(in: top, into: &indexes)

        // Then
        #expect(indexes.count < locator.lineCount)
        #expect(indexes.capacity == capacity)
    }

    @Test func `enumeration can be stopped`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))

        var count = 0

        // When
        locator.enumerateLines(in: CGRect(
            x: 0.0,
            y: 0.0,
            width: 150.0,
            height: frame.height
        )) { (_, stop) in
            count += 1
            stop = true
        }

        // Then
        #expect(count == 1)
    }

    @Test func `first line below`() throws {
        // Given
        let frame = try makeFrame()
        let locator = try #require(LineLocator(frame: frame, renderer: makeRenderer()))
        let line = frame.lines[3]
        let top = line.origin.y - line.ascent

        // When
        let belowNegative = locator.indexOfFirstLine(below: -10.0)
        let belowTop = try #require(locator.indexOfFirstLine(below: top + 1.0))
        let belowAll = locator.indexOfFirstLine(below: 1.0e7)

        // Then
        #expect(belowNegative == 0)
        #expect(belowTop == 2 || belowTop == 3)
        #expect(belowAll == nil)
    }
}
