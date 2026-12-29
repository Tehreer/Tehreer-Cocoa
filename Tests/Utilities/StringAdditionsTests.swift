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

struct StringAdditionsTests {
    @Test func `a boundary in a surrogate pair moves to the start of the code point`() {
        // Given
        let text = "a\u{1F44D}b"

        // When
        let endsInPair = text.substring(forUTF16Range: 0 ..< 2)
        let firstHalf = text.substring(forUTF16Range: 1 ..< 2)
        let secondHalf = text.substring(forUTF16Range: 2 ..< 3)
        let wholePair = text.substring(forUTF16Range: 1 ..< 3)
        let startsInPair = text.substring(forUTF16Range: 2 ..< 4)

        // Then
        #expect(endsInPair == "a")
        #expect(firstHalf == "")
        #expect(secondHalf == "\u{1F44D}")
        #expect(wholePair == "\u{1F44D}")
        #expect(startsInPair == "\u{1F44D}b")
    }

    @Test func `a mark is separate from its letter`() {
        // Given
        let text = "\u{06A9}\u{064E}"

        // When
        let letter = text.substring(forUTF16Range: 0 ..< 1)
        let mark = text.substring(forUTF16Range: 1 ..< 2)

        // Then
        #expect(Array(letter.unicodeScalars) == ["\u{06A9}"])
        #expect(Array(mark.unicodeScalars) == ["\u{064E}"])
    }

    @Test func `pieces join back into the text wherever it is cut`() {
        // Given
        let native = "a\u{1F44D}b \u{06A9}\u{064E} \u{1F468}\u{200D}\u{1F469}"
        let bridged = NSString(string: native) as String

        for text in [native, bridged] {
            let length = text.utf16.count

            for first in 0 ... length {
                for second in first ... length {
                    // When
                    let pieces = [0 ..< first, first ..< second, second ..< length].map {
                        String(text.substring(forUTF16Range: $0))
                    }

                    // Then
                    #expect(Array(pieces.joined().utf16) == Array(text.utf16))
                }
            }
        }
    }

    @Test func `a range after the end is cut`() {
        // Given
        let text = "ab"

        // When
        let endsAfter = text.substring(forUTF16Range: 1 ..< 9)
        let startsAfter = text.substring(forUTF16Range: 5 ..< 9)

        // Then
        #expect(endsAfter == "b")
        #expect(startsAfter == "")
    }
}
