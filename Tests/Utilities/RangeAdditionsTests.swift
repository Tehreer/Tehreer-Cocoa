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

struct RangeAdditionsTests {
    @Test func `code units of a range of a string`() throws {
        // Given
        let string = "a\u{1F44D}b \u{06A9}\u{064E}"
        let emoji = try #require(string.range(of: "\u{1F44D}"))
        let word = try #require(string.range(of: "\u{06A9}\u{064E}"))

        // When
        let ofEmoji = Range(codeUnitsOf: emoji, in: string)
        let ofWord = Range(codeUnitsOf: word, in: string)
        let ofWhole = Range(codeUnitsOf: string.startIndex ..< string.endIndex, in: string)
        let ofEmpty = Range(codeUnitsOf: emoji.upperBound ..< emoji.upperBound, in: string)

        // Then
        #expect(ofEmoji == 1 ..< 3)
        #expect(ofWord == 5 ..< 7)
        #expect(ofWhole == 0 ..< 7)
        #expect(ofEmpty == 3 ..< 3)
    }

    @Test func `a range found in a substring is of the source string`() throws {
        // Given
        let string = "\u{1F44D} abc abc"
        let algorithm = try #require(BidiAlgorithm(string: string))
        let paragraph = try #require(
            algorithm.makeParagraph(codeUnitRange: 0 ..< 10, direction: .leftToRight)
        )
        let line = try #require(paragraph.makeLine(codeUnitRange: 6 ..< 10))
        let word = try #require(line.substring.range(of: "abc"))

        // When
        let range = Range(codeUnitsOf: word, in: string)

        // Then
        #expect(range == 7 ..< 10)
    }
}
