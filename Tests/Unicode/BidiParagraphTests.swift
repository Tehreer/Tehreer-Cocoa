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

import Foundation
import Testing
@testable import TehreerCocoa

/// Tests of the paragraphs of the bidirectional algorithm. In the text "abc " + three Hebrew
/// letters, the first four code units are left-to-right and the last three right-to-left.
struct BidiParagraphTests {
    private let text = "abc \u{05D0}\u{05D1}\u{05D2}"

    private func makeParagraph(of text: String, direction: BaseDirection = .leftToRight) throws -> BidiParagraph {
        let algorithm = try #require(BidiAlgorithm(string: text))

        return try #require(algorithm.makeParagraph(
            codeUnitRange: 0 ..< text.utf16.count,
            direction: direction
        ))
    }

    @Test func `levels and logical runs`() throws {
        // When
        let paragraph = try makeParagraph(of: text)

        // Then
        #expect(paragraph.codeUnitRange == 0 ..< 7)
        #expect(paragraph.baseLevel == 0)
        #expect(Array(paragraph.embeddingLevels) == [0, 0, 0, 0, 1, 1, 1])
        #expect(paragraph.embeddingLevels[5] == 1)

        let runs = Array(paragraph.logicalRuns)
        #expect(runs.map { $0.codeUnitRange } == [0 ..< 4, 4 ..< 7])
        #expect(runs.map { $0.embeddingLevel } == [0, 1])
    }

    @Test func `visual runs of a line`() throws {
        // Given
        let paragraph = try makeParagraph(of: text)

        // When
        let line = try #require(paragraph.makeLine(codeUnitRange: 0 ..< 7))

        // Then
        #expect(line.visualRuns.map { $0.codeUnitRange } == [0 ..< 4, 4 ..< 7])
    }

    @Test func `there is no line after the end of a paragraph`() throws {
        // Given
        let paragraph = try makeParagraph(of: text)

        // When
        let line = paragraph.makeLine(codeUnitRange: 9 ..< 12)

        // Then
        #expect(line == nil)
    }

    @Test func `base level of a right to left paragraph`() throws {
        // When
        let paragraph = try makeParagraph(of: text, direction: .rightToLeft)

        // Then
        #expect(paragraph.baseLevel == 1)
    }

    @Test func `paragraph is a value that outlives the algorithm`() throws {
        // Given
        var paragraph: BidiParagraph?

        do {
            paragraph = try makeParagraph(of: text)
        }

        // When
        // The paragraph keeps the levels and the string after the algorithm that made it is gone,
        // and so does a collection that was taken from it after the paragraph itself is gone.
        var copy = paragraph
        paragraph = nil

        let levels = try #require(copy).embeddingLevels
        copy = nil

        // Then
        #expect(Array(levels) == [0, 0, 0, 0, 1, 1, 1])
        #expect(levels[4] == 1)
    }

    @Test func `line is a value that outlives the paragraph`() throws {
        // Given
        let mirrored = "\u{05D0}(\u{05D1})"
        var line: BidiLine?

        do {
            let paragraph = try makeParagraph(of: mirrored, direction: .rightToLeft)
            line = paragraph.makeLine(codeUnitRange: 0 ..< 4)
        }

        // When
        // The line keeps its runs and the string after the paragraph and the algorithm that made it
        // are gone, and so do the sequences that were taken from it.
        var copy = line
        line = nil

        let runs = try #require(copy).visualRuns
        let pairs = try #require(copy).mirroringPairs
        let range = try #require(copy).codeUnitRange
        copy = nil

        // Then
        #expect(range == 0 ..< 4)
        #expect(runs.map { $0.codeUnitRange } == [0 ..< 4])
        #expect(runs.map { $0.embeddingLevel } == [1])
        #expect(pairs.map { $0.codeUnitIndex } == [1, 3])
        #expect(pairs.map { $0.actualCodePoint } == ["(", ")"])
        #expect(pairs.map { $0.pairingCodePoint } == [")", "("])
    }

    @Test func `iterators of mirroring pairs move on without each other`() throws {
        // Given
        let paragraph = try makeParagraph(of: "\u{05D0}(\u{05D1})", direction: .rightToLeft)
        let pairs = try #require(paragraph.makeLine(codeUnitRange: 0 ..< 4)).mirroringPairs
        let first = pairs.makeIterator()
        let second = pairs.makeIterator()

        // When
        let ofFirst = [first.next(), first.next(), first.next()]
        let ofSecond = second.next()

        // Then
        #expect(ofFirst.map { $0?.codeUnitIndex } == [1, 3, nil])
        #expect(ofSecond?.codeUnitIndex == 1)
    }

    @Test func `runs are equal by their values`() throws {
        // When
        let runs = try Array(makeParagraph(of: text).logicalRuns)
        let same = try Array(makeParagraph(of: text).logicalRuns)
        let other = try Array(makeParagraph(of: "abd \u{05D0}\u{05D1}\u{05D2}").logicalRuns)

        // Then
        #expect(runs == same)
        #expect(Set(runs + same).count == 2)
        #expect(runs[0] != runs[1])

        // The text counts too, though the range and the level are the same.
        #expect(runs[0] != other[0])
        #expect(runs[1] == other[1])
    }

    @Test func `pairs are equal by their values`() throws {
        // Given
        func pairs(of string: String) throws -> [BidiPair] {
            let paragraph = try makeParagraph(of: string, direction: .rightToLeft)

            return Array(try #require(paragraph.makeLine(codeUnitRange: 0 ..< 4)).mirroringPairs)
        }

        // When
        let mirrored = try pairs(of: "\u{05D0}(\u{05D1})")
        let same = try pairs(of: "\u{05D1}(\u{05D0})")
        let other = try pairs(of: "\u{05D0}[\u{05D1}]")

        // Then
        #expect(mirrored == same)
        #expect(mirrored != other)
        #expect(Set(mirrored).count == 2)
    }

    @Test func `paragraphs are equal by their text and levels`() throws {
        // Given
        let paragraph = try makeParagraph(of: text)

        // When
        let copy = paragraph
        let same = try makeParagraph(of: text)
        let rtl = try makeParagraph(of: text, direction: .rightToLeft)
        let otherText = try makeParagraph(of: "abd \u{05D0}\u{05D1}\u{05D2}")
        let shorter = try makeParagraph(of: "abc \u{05D0}\u{05D1}")

        // Then
        #expect(paragraph == copy)
        #expect(paragraph == same)
        #expect(paragraph != rtl)
        #expect(paragraph != otherText)
        #expect(paragraph != shorter)
    }

    @Test func `paragraphs of the same levels are not equal if their base levels differ`() throws {
        // Given
        let hebrew = "\u{05D0}\u{05D1}"

        // When
        let nested = try makeParagraph(of: hebrew, direction: .leftToRight)
        let plain = try makeParagraph(of: hebrew, direction: .rightToLeft)

        // Then
        #expect(Array(nested.embeddingLevels) == Array(plain.embeddingLevels))
        #expect(nested != plain)
    }

    @Test
    func `the place of a paragraph counts in its equality but not the text around it`() throws {
        // Given
        func part(of source: String, at range: Range<Int>) throws -> BidiParagraph {
            let algorithm = try #require(BidiAlgorithm(string: source))

            return try #require(
                algorithm.makeParagraph(codeUnitRange: range, direction: .leftToRight)
            )
        }

        // When
        let first = try part(of: "x\n\(text)", at: 2 ..< 9)
        let otherAround = try part(of: "y\n\(text)", at: 2 ..< 9)
        let moved = try part(of: "xy\n\(text)", at: 3 ..< 10)

        // Then
        #expect(first == otherAround)
        #expect(first != moved)
    }

    @Test func `lines are equal by their text and runs`() throws {
        // Given
        func line(
            of text: String,
            at range: Range<Int>,
            direction: BaseDirection = .leftToRight
        ) throws -> BidiLine {
            let paragraph = try makeParagraph(of: text, direction: direction)

            return try #require(paragraph.makeLine(codeUnitRange: range))
        }

        let first = try line(of: text, at: 1 ..< 6)

        // When
        let copy = first
        let same = try line(of: text, at: 1 ..< 6)
        let shorter = try line(of: text, at: 1 ..< 5)
        let rtl = try line(of: text, at: 1 ..< 6, direction: .rightToLeft)
        let otherText = try line(of: "abd \u{05D0}\u{05D1}\u{05D2}", at: 1 ..< 6)
        let otherAround = try line(of: "xbc \u{05D0}\u{05D1}\u{05D3}", at: 1 ..< 6)

        // Then
        #expect(first == copy)
        #expect(first == same)
        #expect(first != shorter)
        #expect(first != rtl)
        #expect(first != otherText)

        // The text around the line does not count.
        #expect(first == otherAround)
    }

    @Test func `substrings are slices of the source string`() throws {
        // Given
        let source = "x\n\(text)"
        let algorithm = try #require(BidiAlgorithm(string: source))

        // When
        let paragraph = try #require(algorithm.makeParagraph(
            codeUnitRange: 2 ..< source.utf16.count,
            direction: .leftToRight
        ))
        let line = try #require(paragraph.makeLine(codeUnitRange: 3 ..< 8))

        // Then
        #expect(paragraph.substring == text)
        #expect(line.substring == "bc \u{05D0}\u{05D1}")
        #expect(source[paragraph.substring.startIndex...] == text)

        // The runs join back into the text that they are of.
        #expect(paragraph.logicalRuns.map { $0.substring }.joined() == text)
        #expect(line.visualRuns.map { $0.substring } == ["bc ", "\u{05D0}\u{05D1}"])
    }

    @Test func `paragraph is used from many threads`() throws {
        // Given
        let paragraph = try makeParagraph(of: text)
        let failures = FailureCounter()

        // When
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

        // Then
        #expect(failures.value == 0)
    }
}
