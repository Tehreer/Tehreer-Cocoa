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

    @Test func `levels and runs`() throws {
        let paragraph = try makeParagraph(of: text)

        #expect(paragraph.codeUnitRange == 0 ..< 7)
        #expect(paragraph.baseLevel == 0)
        #expect(Array(paragraph.embeddingLevels) == [0, 0, 0, 0, 1, 1, 1])
        #expect(paragraph.embeddingLevels[5] == 1)

        let runs = Array(paragraph.logicalRuns)
        #expect(runs.map { $0.codeUnitRange } == [0 ..< 4, 4 ..< 7])
        #expect(runs.map { $0.embeddingLevel } == [0, 1])

        let line = try #require(paragraph.makeLine(codeUnitRange: 0 ..< 7))
        #expect(line.visualRuns.map { $0.codeUnitRange } == [0 ..< 4, 4 ..< 7])
        #expect(paragraph.makeLine(codeUnitRange: 9 ..< 12) == nil)

        try #expect(makeParagraph(of: text, direction: .rightToLeft).baseLevel == 1)
    }

    @Test func `paragraph is a value that outlives the algorithm`() throws {
        var paragraph: BidiParagraph?

        do {
            paragraph = try makeParagraph(of: text)
        }

        // The paragraph keeps the levels and the string after the algorithm that made it is gone,
        // and so does a collection that was taken from it after the paragraph itself is gone.
        var copy = paragraph
        paragraph = nil

        let levels = try #require(copy).embeddingLevels
        copy = nil

        #expect(Array(levels) == [0, 0, 0, 0, 1, 1, 1])
        #expect(levels[4] == 1)
    }

    @Test func `line is a value that outlives the paragraph`() throws {
        let mirrored = "\u{05D0}(\u{05D1})"
        var line: BidiLine?

        do {
            line = try makeParagraph(of: mirrored, direction: .rightToLeft).makeLine(codeUnitRange: 0 ..< 4)
        }

        // The line keeps its runs and the string after the paragraph and the algorithm that made it
        // are gone, and so do the sequences that were taken from it.
        var copy = line
        line = nil

        let runs = try #require(copy).visualRuns
        let pairs = try #require(copy).mirroringPairs
        let range = try #require(copy).codeUnitRange
        copy = nil

        #expect(range == 0 ..< 4)
        #expect(runs.map { $0.codeUnitRange } == [0 ..< 4])
        #expect(runs.map { $0.embeddingLevel } == [1])
        #expect(pairs.map { $0.codeUnitIndex } == [1, 3])
        #expect(pairs.map { $0.actualCodePoint } == ["(", ")"])
        #expect(pairs.map { $0.pairingCodePoint } == [")", "("])

        // Every iterator has a locator of its own, which moves on without the others.
        let first = pairs.makeIterator()
        let second = pairs.makeIterator()
        #expect(first.next()?.codeUnitIndex == 1)
        #expect(first.next()?.codeUnitIndex == 3)
        #expect(first.next() == nil)
        #expect(second.next()?.codeUnitIndex == 1)
    }

    @Test func `runs and pairs are equal by their values`() throws {
        let runs = try Array(makeParagraph(of: text).logicalRuns)
        let same = try Array(makeParagraph(of: text).logicalRuns)

        #expect(runs == same)
        #expect(Set(runs + same).count == 2)
        #expect(runs[0] != runs[1])

        // The text counts too, though the range and the level are the same.
        let other = try Array(makeParagraph(of: "abd \u{05D0}\u{05D1}\u{05D2}").logicalRuns)
        #expect(runs[0] != other[0])
        #expect(runs[1] == other[1])

        func pairs(of string: String) throws -> [BidiPair] {
            let paragraph = try makeParagraph(of: string, direction: .rightToLeft)

            return Array(try #require(paragraph.makeLine(codeUnitRange: 0 ..< 4)).mirroringPairs)
        }

        let mirrored = try pairs(of: "\u{05D0}(\u{05D1})")
        try #expect(mirrored == pairs(of: "\u{05D1}(\u{05D0})"))
        try #expect(mirrored != pairs(of: "\u{05D0}[\u{05D1}]"))
        #expect(Set(mirrored).count == 2)
    }

    @Test func `paragraphs are equal by their text and levels`() throws {
        let paragraph = try makeParagraph(of: text)
        let copy = paragraph

        #expect(paragraph == copy)
        try #expect(paragraph == makeParagraph(of: text))
        try #expect(paragraph != makeParagraph(of: text, direction: .rightToLeft))
        try #expect(paragraph != makeParagraph(of: "abd \u{05D0}\u{05D1}\u{05D2}"))
        try #expect(paragraph != makeParagraph(of: "abc \u{05D0}\u{05D1}"))

        // The base level counts too, though the levels are the same.
        let hebrew = "\u{05D0}\u{05D1}"
        let nested = try makeParagraph(of: hebrew, direction: .leftToRight)
        let plain = try makeParagraph(of: hebrew, direction: .rightToLeft)
        #expect(Array(nested.embeddingLevels) == Array(plain.embeddingLevels))
        #expect(nested != plain)

        // The text around a paragraph does not count, but its place does.
        func part(of source: String, at range: Range<Int>) throws -> BidiParagraph {
            let algorithm = try #require(BidiAlgorithm(string: source))

            return try #require(algorithm.makeParagraph(codeUnitRange: range, direction: .leftToRight))
        }

        let first = try part(of: "x\n\(text)", at: 2 ..< 9)
        try #expect(first == part(of: "y\n\(text)", at: 2 ..< 9))
        try #expect(first != part(of: "xy\n\(text)", at: 3 ..< 10))
    }

    @Test func `lines are equal by their text and runs`() throws {
        func line(
            of text: String,
            at range: Range<Int>,
            direction: BaseDirection = .leftToRight
        ) throws -> BidiLine {
            let paragraph = try makeParagraph(of: text, direction: direction)

            return try #require(paragraph.makeLine(codeUnitRange: range))
        }

        let first = try line(of: text, at: 1 ..< 6)
        let copy = first

        #expect(first == copy)
        try #expect(first == line(of: text, at: 1 ..< 6))
        try #expect(first != line(of: text, at: 1 ..< 5))
        try #expect(first != line(of: text, at: 1 ..< 6, direction: .rightToLeft))
        try #expect(first != line(of: "abd \u{05D0}\u{05D1}\u{05D2}", at: 1 ..< 6))

        // The text around the line does not count.
        try #expect(first == line(of: "xbc \u{05D0}\u{05D1}\u{05D3}", at: 1 ..< 6))
    }

    @Test func `substrings are slices of the source string`() throws {
        let source = "x\n\(text)"
        let algorithm = try #require(BidiAlgorithm(string: source))
        let paragraph = try #require(algorithm.makeParagraph(
            codeUnitRange: 2 ..< source.utf16.count,
            direction: .leftToRight
        ))
        let line = try #require(paragraph.makeLine(codeUnitRange: 3 ..< 8))

        #expect(paragraph.substring == text)
        #expect(line.substring == "bc \u{05D0}\u{05D1}")
        #expect(source[paragraph.substring.startIndex...] == text)

        // The runs join back into the text that they are of.
        #expect(paragraph.logicalRuns.map { $0.substring }.joined() == text)
        #expect(line.visualRuns.map { $0.substring } == ["bc ", "\u{05D0}\u{05D1}"])
    }

    @Test func `paragraph is used from many threads`() throws {
        let paragraph = try makeParagraph(of: text)
        let failures = FailureCounter()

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

        #expect(failures.value == 0)
    }
}
