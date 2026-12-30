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

/// Tests of the Unicode properties of code points.
struct CodePointTests {
    @Test func `code points`() {
        // When
        let latinClass = CodePoint.bidiClass(of: "a")
        let arabicClass = CodePoint.bidiClass(of: "\u{0627}")
        let category = CodePoint.generalCategory(of: "A")
        let script = CodePoint.script(of: "\u{0627}")
        let mirror = CodePoint.mirror(of: "(")
        let missingMirror = CodePoint.mirror(of: "a")
        let tag = Script.arabic.unicodeTag

        // Then
        #expect(latinClass == .leftToRight)
        #expect(arabicClass == .arabicLetter)
        #expect(category == .uppercaseLetter)
        #expect(script == .arabic)
        #expect(mirror == ")")
        #expect(missingMirror == nil)
        #expect(tag == "Arab")
    }
}
