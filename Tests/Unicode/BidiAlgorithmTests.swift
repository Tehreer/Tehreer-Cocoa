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
@testable import TehreerCocoa

/// Tests of the bidirectional algorithm.
struct BidiAlgorithmTests {
    @Test func `string is the one that it was created with`() throws {
        // Given
        let string = "a\u{1F44D} \u{0627}\u{064E}"

        // When
        let algorithm = try #require(BidiAlgorithm(string: string))

        // Then
        #expect(algorithm.string == string)
    }

    @Test func `bidi classes`() throws {
        // Given
        let algorithm = try #require(BidiAlgorithm(string: "a\u{0627}1"))

        // When
        let classes = Array(algorithm.bidiClasses)

        // Then
        #expect(classes == [.leftToRight, .arabicLetter, .europeanNumber])
    }

    @Test func `there is a bidi class for each code unit`() throws {
        // Given
        let string = "a\u{1F44D}\u{0627}"
        let algorithm = try #require(BidiAlgorithm(string: string))

        // When
        let classes = algorithm.bidiClasses

        // Then
        #expect(classes.count == string.utf16.count)
        #expect(classes[0] == .leftToRight)
        #expect(classes[3] == .arabicLetter)
    }
}
