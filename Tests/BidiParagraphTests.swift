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

/// Tests of the paragraphs of the bidirectional algorithm. In the text "abc " + three Hebrew
/// letters, the first four code units are left-to-right and the last three right-to-left.
final class BidiParagraphTests: XCTestCase {
    private let text = "abc \u{05D0}\u{05D1}\u{05D2}"

    private func makeParagraph(of text: String, direction: BaseDirection = .leftToRight) throws -> BidiParagraph {
        let algorithm = try XCTUnwrap(BidiAlgorithm(string: text))

        return try XCTUnwrap(algorithm.makeParagraph(
            codeUnitRange: 0 ..< text.utf16.count,
            direction: direction
        ))
    }

    func testLevelsAndRuns() throws {
        let paragraph = try makeParagraph(of: text)

        XCTAssertEqual(paragraph.codeUnitRange, 0 ..< 7)
        XCTAssertEqual(paragraph.baseLevel, 0)
        XCTAssertEqual(Array(paragraph.embeddingLevels), [0, 0, 0, 0, 1, 1, 1])
        XCTAssertEqual(paragraph.embeddingLevels[text.index(text.startIndex, offsetBy: 5)], 1)

        let runs = Array(paragraph.logicalRuns)
        XCTAssertEqual(runs.map { $0.codeUnitRange }, [0 ..< 4, 4 ..< 7])
        XCTAssertEqual(runs.map { $0.embeddingLevel }, [0, 1])

        let line = try XCTUnwrap(paragraph.makeLine(codeUnitRange: 0 ..< 7))
        XCTAssertEqual(line.visualRuns.map { $0.codeUnitRange }, [0 ..< 4, 4 ..< 7])
        XCTAssertNil(paragraph.makeLine(codeUnitRange: 9 ..< 12))

        XCTAssertEqual(try makeParagraph(of: text, direction: .rightToLeft).baseLevel, 1)
    }

    func testParagraphIsAValueThatOutlivesTheAlgorithm() throws {
        var paragraph: BidiParagraph?

        do {
            paragraph = try makeParagraph(of: text)
        }

        // The paragraph keeps the levels and the string after the algorithm that made it is gone,
        // and so does a collection that was taken from it after the paragraph itself is gone.
        var copy: BidiParagraph? = try XCTUnwrap(paragraph)
        paragraph = nil

        let levels = try XCTUnwrap(copy).embeddingLevels
        copy = nil

        XCTAssertEqual(Array(levels), [0, 0, 0, 0, 1, 1, 1])
        XCTAssertEqual(levels[text.index(text.startIndex, offsetBy: 4)], 1)
    }

    func testLineIsAValueThatOutlivesTheParagraph() throws {
        let mirrored = "\u{05D0}(\u{05D1})"
        var line: BidiLine?

        do {
            line = try makeParagraph(of: mirrored, direction: .rightToLeft).makeLine(codeUnitRange: 0 ..< 4)
        }

        // The line keeps its runs and the string after the paragraph and the algorithm that made it
        // are gone, and so do the sequences that were taken from it.
        var copy: BidiLine? = try XCTUnwrap(line)
        line = nil

        let runs = try XCTUnwrap(copy).visualRuns
        let pairs = try XCTUnwrap(copy).mirroringPairs
        let range = try XCTUnwrap(copy).codeUnitRange
        copy = nil

        XCTAssertEqual(range, 0 ..< 4)
        XCTAssertEqual(runs.map { $0.codeUnitRange }, [0 ..< 4])
        XCTAssertEqual(runs.map { $0.embeddingLevel }, [1])
        XCTAssertEqual(pairs.map { $0.codeUnitIndex }, [1, 3])
        XCTAssertEqual(pairs.map { $0.actualCodePoint }, ["(", ")"])
        XCTAssertEqual(pairs.map { $0.pairingCodePoint }, [")", "("])

        // Every iterator has a locator of its own, which moves on without the others.
        let first = pairs.makeIterator()
        let second = pairs.makeIterator()
        XCTAssertEqual(first.next()?.codeUnitIndex, 1)
        XCTAssertEqual(first.next()?.codeUnitIndex, 3)
        XCTAssertNil(first.next())
        XCTAssertEqual(second.next()?.codeUnitIndex, 1)
    }

    func testParagraphIsUsedFromManyThreads() throws {
        let paragraph = try makeParagraph(of: text)
        let failures = ParagraphCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = paragraph
            let line = local.makeLine(codeUnitRange: 0 ..< 7)

            failures.record(
                Array(local.embeddingLevels) == [0, 0, 0, 0, 1, 1, 1]
                    && local.logicalRuns.map { $0.embeddingLevel } == [0, 1]
                    && line?.visualRuns.count == 2
                    && line?.mirroringPairs.map({ $0.codeUnitIndex }) == []
            )
        }

        XCTAssertEqual(failures.value, 0)
    }
}

/// Counts the results that went wrong, from any thread.
private final class ParagraphCounter: @unchecked Sendable {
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
