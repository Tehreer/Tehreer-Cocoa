//
// Copyright (C) 2026 Muhammad Tayyab Akram
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

import Testing
@testable import TehreerCocoa

struct ScriptClassifierTests {
    private func runs(of string: String) -> [ScriptRun] {
        let classifier = ScriptClassifier(string: string)

        return Array(classifier.scriptRuns(forCodeUnitRange: 0 ..< string.utf16.count))
    }

    @Test func `runs are equal by text, range and script`() {
        // When
        let first = runs(of: "abc\u{0627}\u{0628}")
        let same = runs(of: "abc\u{0627}\u{0628}")
        let other = runs(of: "cba\u{0627}\u{0628}")
        let longer = runs(of: "abcd\u{0627}")

        // Then
        #expect(first.map { $0.script } == [.latin, .arabic])
        #expect(first == same)
        #expect(Set(first + same).count == 2)
        #expect(first[0] != first[1])
        #expect(first[0] != longer[0])
        #expect(first[0] != other[0])
        #expect(first[1] == other[1])
        #expect(first.map { $0.substring } == ["abc", "\u{0627}\u{0628}"])
    }
}
