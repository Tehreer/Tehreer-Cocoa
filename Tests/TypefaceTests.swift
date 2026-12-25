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

/// Tests of the additions to typefaces: table reads, scalability, bitmap strikes and glyph names.
struct TypefaceTests {
    private func makeTypeface(_ name: String) throws -> Typeface {
        return try #require(FontFile(path: TestFonts.path(name))).typefaces[0]
    }

    @Test func tables() throws {
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        let size = typeface.sizeOfTable("head")

        #expect(size > 0)
        #expect(typeface.dataOfTable("head")?.count == size)
        #expect(typeface.dataOfTable("head", offset: 4, length: 8)?.count == 8)
        #expect(typeface.dataOfTable("head", offset: size - 2, length: 8)?.count == 2)
        #expect(typeface.dataOfTable("head", offset: size, length: 8) == nil)
        #expect(typeface.sizeOfTable("ZZZZ") == 0)
        #expect(typeface.dataOfTable("ZZZZ") == nil)
    }

    @Test func `is variable`() throws {
        try #expect(!makeTypeface("Roboto-Regular.abc.ttf").isVariable)
        try #expect(makeTypeface("Roboto-Variable.abc.ttf").isVariable)
    }

    @Test func `scalable and strikes`() throws {
        let outline = try makeTypeface("Roboto-Regular.abc.ttf")
        #expect(outline.isScalable)
        #expect(outline.bitmapStrikes.isEmpty)

        let emoji = try makeTypeface("NotoColorEmoji-CBDT.flags.ttf")
        #expect(!emoji.isScalable)
        #expect(!emoji.bitmapStrikes.isEmpty)
    }

    @Test func `glyph names`() throws {
        // The names come from the post table of the font.
        let typeface = try makeTypeface("Roboto-Regular.names.ttf")

        #expect(typeface.glyphName(forGlyph: 1) == "a")
        #expect(typeface.glyphName(forGlyph: 0) == ".notdef")
        #expect(typeface.glyphName(forGlyph: 100) == nil)
        #expect(typeface.variantGlyphID(forCodePoint: 0x61, selector: 0xFE00) == 0)
        #expect(!TehreerCore.version.isEmpty)
    }
}
