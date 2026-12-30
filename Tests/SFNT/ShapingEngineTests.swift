//
// Copyright (C) 2019-2026 Muhammad Tayyab Akram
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

/// Tests of the shaping engine and its results. In the test font, the glyphs 'a', 'b' and 'c' are
/// 1114, 1149 and 1072 units wide at a type size of 2048, and any other character shows the missing
/// glyph that is 908 units wide.
struct ShapingEngineTests {
    private func makeEngine() throws -> ShapingEngine {
        let fontFile = try #require(FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf")))

        let engine = ShapingEngine()
        engine.typeface = fontFile.typefaces[0]
        engine.typeSize = 2048.0

        return engine
    }

    @Test func `default properties`() {
        // When
        let engine = ShapingEngine()

        // Then
        #expect(engine.typeface == nil)
        #expect(engine.typeSize == 16.0)
        #expect(engine.scriptTag == "DFLT")
        #expect(engine.languageTag == "dflt")
        #expect(engine.writingDirection == .leftToRight)
        #expect(engine.shapingOrder == .forward)
        #expect(engine.fontFeatures.isEmpty)
    }

    @Test func `properties are read back as they were set`() throws {
        // Given
        let fontFile = try #require(FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf")))
        let typeface = fontFile.typefaces[0]
        let engine = ShapingEngine()

        // When
        engine.typeface = typeface
        engine.typeSize = 24.5
        engine.scriptTag = "arab"
        engine.languageTag = "URD "
        engine.writingDirection = .rightToLeft
        engine.shapingOrder = .backward
        engine.fontFeatures = [
            FontFeature(tag: "liga", value: 0), FontFeature(tag: "kern", value: 1)
        ]

        // Then
        #expect(engine.typeface === typeface)
        #expect(engine.typeSize == 24.5)
        #expect(engine.scriptTag == "arab")
        #expect(engine.languageTag == "URD ")
        #expect(engine.writingDirection == .rightToLeft)
        #expect(engine.shapingOrder == .backward)
        #expect(
            engine.fontFeatures == [
                FontFeature(tag: "liga", value: 0), FontFeature(tag: "kern", value: 1)
            ]
        )
    }

    @Test func `language tag of a language name`() {
        // Given
        let name = "ur-PK"

        // When
        let tag = ShapingEngine.languageTag(forName: name)

        // Then
        #expect(tag == "URD ")
    }

    @Test func `default directions`() {
        // When
        let latin = ShapingEngine.defaultDirectionForScript("latn")
        let arabic = ShapingEngine.defaultDirectionForScript("arab")
        let hebrew = ShapingEngine.defaultDirectionForScript("hebr")

        // Then
        #expect(latin == .leftToRight)
        #expect(arabic == .rightToLeft)
        #expect(hebrew == .rightToLeft)
    }

    @Test func `shaping forward`() throws {
        // Given
        let engine = try makeEngine()

        // When
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // Then
        #expect(result.codeUnitRange == 0 ..< 3)
        #expect(!result.isBackward)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
        #expect(Array(result.glyphAdvances) == [1114.0, 1149.0, 1072.0])
        #expect(result.glyphOffsets.map { $0.x } == [0.0, 0.0, 0.0])
        #expect(Array(result.clusterMap) == [0, 1, 2])
    }

    @Test func `shaping a range`() throws {
        // Given
        let engine = try makeEngine()

        // When
        let result = engine.shape(string: "xabcx", codeUnitRange: 1 ..< 4)

        // Then
        #expect(result.codeUnitRange == 1 ..< 4)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
        #expect(result.substring == "abc")
    }

    @Test func `results are equal by the text that was shaped`() throws {
        // Given
        let engine = try makeEngine()

        // When
        let result = engine.shape(string: "xabcx", codeUnitRange: 1 ..< 4)
        let same = engine.shape(string: "yabcy", codeUnitRange: 1 ..< 4)
        let moved = engine.shape(string: "xxabc", codeUnitRange: 2 ..< 5)

        // Then
        #expect(result == same)
        #expect(result != moved)
    }

    @Test func `results of separate characters that show the missing glyph are not equal`() throws {
        // Given
        let engine = try makeEngine()

        // When
        let x = engine.shape(string: "x", codeUnitRange: 0 ..< 1)
        let y = engine.shape(string: "y", codeUnitRange: 0 ..< 1)

        // Then
        #expect(Array(x.glyphIDs) == Array(y.glyphIDs))
        #expect(x != y)
    }

    @Test func `shaping a range that splits a surrogate pair`() throws {
        // Given
        let engine = try makeEngine()

        for range in [1 ..< 2, 2 ..< 3, 0 ..< 2, 2 ..< 4] {
            // When
            let result = engine.shape(string: "a\u{1F44D}b", codeUnitRange: range)

            // Then
            // Each half is a code unit of its own, so the result has as many as its range.
            #expect(result.codeUnitRange == range)
            #expect(result.clusterMap.count == range.count)
            #expect(result.clusterMap.allSatisfy { result.glyphIDs.indices.contains($0) })
        }
    }

    @Test func `missing glyphs`() throws {
        // Given
        let engine = try makeEngine()

        // When
        let result = engine.shape(string: "a b", codeUnitRange: 0 ..< 3)

        // Then
        #expect(Array(result.glyphIDs) == [1, 0, 2])
        #expect(Array(result.glyphAdvances) == [1114.0, 908.0, 1149.0])
    }

    @Test func `type size scales advances`() throws {
        // Given
        let engine = try makeEngine()
        engine.typeSize = 1024.0

        // When
        let result = engine.shape(string: "ab", codeUnitRange: 0 ..< 2)

        // Then
        #expect(Array(result.glyphAdvances) == [557.0, 574.5])
    }

    @Test func `shaping from right to left`() throws {
        // Given
        let engine = try makeEngine()
        engine.writingDirection = .rightToLeft

        // When
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // Then
        // The text is in its logical order, as it is shaped forward. Only the pen moves left.
        #expect(!result.isBackward)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
        #expect(Array(result.clusterMap) == [0, 1, 2])
        #expect(result.makeCaretEdges(caretStops: nil) == [3335.0, 2221.0, 1072.0, 0.0])
    }

    @Test func `shaping backward`() throws {
        // Given
        let engine = try makeEngine()
        engine.writingDirection = .leftToRight
        engine.shapingOrder = .backward

        // When
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // Then
        // Backward order reads the text from its end, which a left to right direction flips back.
        #expect(result.isBackward)
        #expect(Array(result.glyphIDs) == [3, 2, 1])
        #expect(Array(result.clusterMap) == [2, 1, 0])
    }

    @Test func `caret edges`() throws {
        // Given
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // When
        let everyEdge = result.makeCaretEdges(caretStops: nil)
        let withoutSecond = result.makeCaretEdges(caretStops: [true, false, true])
        let withoutFirst = result.makeCaretEdges(caretStops: [false, true, true])
        let withoutThird = result.makeCaretEdges(caretStops: [true, true, false])

        // Then
        #expect(everyEdge == [0.0, 1114.0, 2263.0, 3335.0])

        // Without a caret stop before a cluster, the edge before it is the one after the cluster
        // that comes first.
        #expect(withoutSecond == [0.0, 1114.0, 1114.0, 3335.0])
        #expect(withoutFirst == [0.0, 0.0, 2263.0, 3335.0])
        #expect(withoutThird == [0.0, 1114.0, 2263.0, 3335.0])
    }

    @Test func `result outlives engine`() throws {
        // Given
        var engine: ShapingEngine? = try makeEngine()
        let result = engine!.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // When
        engine = nil

        // Then
        #expect(Array(result.glyphIDs) == [1, 2, 3])
    }

    @Test func `a copy of a result is equal to it`() throws {
        // Given
        let result = try makeEngine().shape(string: "abc", codeUnitRange: 0 ..< 3)

        // When
        let copy = result

        // Then
        #expect(copy == result)
    }

    @Test func `the glyphs of a result outlive it`() throws {
        // Given
        var result: ShapingResult? = try makeEngine().shape(string: "abc", codeUnitRange: 0 ..< 3)
        let glyphs = try #require(result).glyphIDs

        // When
        result = nil

        // Then
        #expect(Array(glyphs) == [1, 2, 3])
    }

    @Test func `results that are shaped separately are equal by what they hold`() throws {
        // Given
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // When
        let same = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        let moved = engine.shape(string: "xabc", codeUnitRange: 1 ..< 4)
        let otherText = engine.shape(string: "abd", codeUnitRange: 0 ..< 3)
        let shorter = engine.shape(string: "ab", codeUnitRange: 0 ..< 2)

        // Then
        #expect(same == result)
        #expect(moved.glyphIDs.count == 3)
        #expect(moved != result)
        #expect(otherText != result)
        #expect(shorter != result)
    }

    @Test func `results of another direction are not equal`() throws {
        // Given
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // When
        engine.writingDirection = .rightToLeft
        let rtl = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // Then
        #expect(rtl != result)
    }

    @Test func `result is used from many threads`() throws {
        // Given
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        let wrong = FailureCounter()

        // When
        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let copy = result
            wrong.record(
                Array(copy.glyphIDs) == [1, 2, 3]
                    && copy.glyphAdvances.reduce(0, +) == 3335.0
                    && copy.makeCaretEdges(caretStops: nil).count == 4
            )
        }

        // Then
        #expect(wrong.value == 0)
    }

    @Test func features() throws {
        // Given
        let engine = try makeEngine()
        engine.fontFeatures = [
            FontFeature(tag: "kern", value: 0), FontFeature(tag: "liga", value: 1)
        ]

        // When
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // Then
        #expect(Array(result.glyphIDs) == [1, 2, 3])
    }

    @Test func `font features are removed by an empty set`() throws {
        // Given
        let engine = try makeEngine()
        engine.fontFeatures = [FontFeature(tag: "liga", value: 0)]

        // When
        engine.fontFeatures = []

        // Then
        #expect(engine.fontFeatures.isEmpty)
    }

    @Test func `values of font features are kept within the limits`() throws {
        // Given
        let engine = try makeEngine()

        // When
        engine.fontFeatures = [
            FontFeature(tag: "liga", value: -1), FontFeature(tag: "salt", value: Int.max)
        ]

        // Then
        #expect(
            engine.fontFeatures == [
                FontFeature(tag: "liga", value: 0),
                FontFeature(tag: "salt", value: Int(UInt32.max))
            ]
        )
    }

    /// The glyphs of a word whose first letter has another form at the start of a word.
    private func makeUrduGlyphs(_ features: Set<FontFeature>) throws -> [GlyphID] {
        let fontFile = try #require(FontFile(path: TestFonts.path("NotoNastaliqUrdu-Regular.ttf")))
        let engine = ShapingEngine()
        engine.typeface = fontFile.typefaces[0]
        engine.scriptTag = "arab"
        engine.writingDirection = .rightToLeft
        engine.fontFeatures = features

        return Array(engine.shape(string: "بب", codeUnitRange: 0 ..< 2).glyphIDs)
    }

    @Test func `a font feature is turned off`() throws {
        // Given
        let usual = try makeUrduGlyphs([])

        // When
        let glyphs = try makeUrduGlyphs([FontFeature(tag: "init", value: 0)])

        // Then
        #expect(glyphs != usual)
    }

    @Test func `the greatest value of a font feature is used`() throws {
        // Given
        let usual = try makeUrduGlyphs([])

        // When
        let glyphs = try makeUrduGlyphs([
            FontFeature(tag: "init", value: 1), FontFeature(tag: "init", value: 0)
        ])

        // Then
        #expect(glyphs == usual)
    }
}
