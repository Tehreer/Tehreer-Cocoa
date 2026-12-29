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
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")

        // When
        let size = typeface.sizeOfTable("head")
        let whole = typeface.dataOfTable("head")
        let part = typeface.dataOfTable("head", offset: 4, length: 8)
        let end = typeface.dataOfTable("head", offset: size - 2, length: 8)
        let afterEnd = typeface.dataOfTable("head", offset: size, length: 8)
        let missingSize = typeface.sizeOfTable("ZZZZ")
        let missing = typeface.dataOfTable("ZZZZ")

        // Then
        #expect(size > 0)
        #expect(whole?.count == size)
        #expect(part?.count == 8)
        #expect(end?.count == 2)
        #expect(afterEnd == nil)
        #expect(missingSize == 0)
        #expect(missing == nil)
    }

    @Test func `is variable`() throws {
        // When
        let fixed = try makeTypeface("Roboto-Regular.abc.ttf")
        let variable = try makeTypeface("Roboto-Variable.abc.ttf")

        // Then
        #expect(!fixed.isVariable)
        #expect(variable.isVariable)
    }

    @Test func `scalable and strikes`() throws {
        // When
        let outline = try makeTypeface("Roboto-Regular.abc.ttf")
        let emoji = try makeTypeface("NotoColorEmoji-CBDT.flags.ttf")

        // Then
        #expect(outline.isScalable)
        #expect(outline.bitmapStrikes.isEmpty)

        #expect(!emoji.isScalable)
        #expect(!emoji.bitmapStrikes.isEmpty)
    }

    @Test func `glyph names`() throws {
        // Given
        // The names come from the post table of the font.
        let typeface = try makeTypeface("Roboto-Regular.names.ttf")

        // When
        let letter = typeface.glyphName(forGlyph: 1)
        let notdef = typeface.glyphName(forGlyph: 0)
        let outOfRange = typeface.glyphName(forGlyph: 100)
        let variant = typeface.variantGlyphID(forCodePoint: 0x61, selector: 0xFE00)

        // Then
        #expect(letter == "a")
        #expect(notdef == ".notdef")
        #expect(outOfRange == nil)
        #expect(variant == 0)
        #expect(!TehreerCore.version.isEmpty)
    }
}
