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
        let typeface = try makeTypeface()

        let head = try #require(HeadTable(typeface: typeface))
        #expect(head.unitsPerEm == typeface.unitsPerEm)
        #expect(head.magicNumber == 0x5F0F3CF5)

        let maxp = try #require(MaxpTable(typeface: typeface))
        #expect(maxp.numGlyphs == typeface.glyphCount)

        let hhea = try #require(HheaTable(typeface: typeface))
        #expect(Int(hhea.ascender) == typeface.ascent)

        let os2 = try #require(OS2Table(typeface: typeface))
        #expect(os2.panose.count == 10)

        let post = try #require(PostTable(typeface: typeface))
        #expect(post.numberOfGlyphs == typeface.glyphCount)
        #expect(post.glyphName(at: 1) == "a")
    }

    @Test func `name table`() throws {
        let typeface = try makeTypeface()
        let table = try #require(NameTable(typeface: typeface))

        #expect(table.recordCount > 0)

        let family = table.records.first { $0.nameID == 1 && $0.string != nil }
        #expect(family?.string == typeface.familyName)
    }

    @Test func `code points`() {
        #expect(CodePoint.bidiClass(of: "a") == .leftToRight)
        #expect(CodePoint.bidiClass(of: "\u{0627}") == .arabicLetter)
        #expect(CodePoint.generalCategory(of: "A") == .uppercaseLetter)
        #expect(CodePoint.script(of: "\u{0627}") == .arabic)
        #expect(CodePoint.mirror(of: "(") == ")")
        #expect(CodePoint.mirror(of: "a") == nil)
        #expect(Script.arabic.unicodeTag == "Arab")
    }

    @Test func `bidi classes`() throws {
        let algorithm = try #require(BidiAlgorithm(string: "a\u{0627}1"))

        #expect(
            Array(algorithm.characterBidiClasses) == [.leftToRight, .arabicLetter, .europeanNumber]
        )
    }
}
