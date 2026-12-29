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

/// Tests of the SFNT tables and the Unicode properties of code points.
struct SFNTTableTests {
    private func makeTypeface(_ name: String = "Roboto-Regular.names.ttf") throws -> Typeface {
        return try #require(FontFile(path: TestFonts.path(name))).typefaces[0]
    }

    @Test func tables() throws {
        // Given
        let typeface = try makeTypeface()

        // When
        let head = try #require(HeadTable(typeface: typeface))
        let maxp = try #require(MaxpTable(typeface: typeface))
        let hhea = try #require(HheaTable(typeface: typeface))
        let os2 = try #require(OS2Table(typeface: typeface))
        let post = try #require(PostTable(typeface: typeface))

        // Then
        #expect(head.unitsPerEm == typeface.unitsPerEm)
        #expect(head.magicNumber == 0x5F0F3CF5)

        #expect(maxp.numGlyphs == typeface.glyphCount)

        #expect(Int(hhea.ascender) == typeface.ascent)

        #expect(os2.panose.count == 10)

        #expect(post.numberOfGlyphs == typeface.glyphCount)
        #expect(post.glyphName(at: 1) == "a")
    }

    @Test func `name table`() throws {
        // Given
        let typeface = try makeTypeface()

        // When
        let table = try #require(NameTable(typeface: typeface))

        // Then
        #expect(table.recordCount > 0)

        let family = table.records.first { $0.nameID == 1 && $0.string != nil }
        #expect(family?.string == typeface.familyName)
    }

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

    @Test func `bidi classes`() throws {
        // Given
        let algorithm = try #require(BidiAlgorithm(string: "a\u{0627}1"))

        // When
        let classes = Array(algorithm.characterBidiClasses)

        // Then
        #expect(classes == [.leftToRight, .arabicLetter, .europeanNumber])
    }
}
