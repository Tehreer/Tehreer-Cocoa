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

    @Test func `defaults and round trips`() throws {
        let engine = ShapingEngine()
        #expect(engine.typeface == nil)
        #expect(engine.typeSize == 16.0)
        #expect(engine.scriptTag == "DFLT")
        #expect(engine.languageTag == "dflt")
        #expect(engine.writingDirection == .leftToRight)
        #expect(engine.shapingOrder == .forward)
        #expect(engine.openTypeFeatures.isEmpty)

        let fontFile = try #require(FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf")))
        let typeface = fontFile.typefaces[0]

        engine.typeface = typeface
        engine.typeSize = 24.5
        engine.scriptTag = "arab"
        engine.languageTag = "URD "
        engine.writingDirection = .rightToLeft
        engine.shapingOrder = .backward
        engine.openTypeFeatures = ["liga": 0, "kern": 1]

        #expect(engine.typeface === typeface)
        #expect(engine.typeSize == 24.5)
        #expect(engine.scriptTag == "arab")
        #expect(engine.languageTag == "URD ")
        #expect(engine.writingDirection == .rightToLeft)
        #expect(engine.shapingOrder == .backward)
        #expect(engine.openTypeFeatures == ["liga": 0, "kern": 1])

        #expect(ShapingEngine.languageTag(forName: "ur-PK") == "URD ")
    }

    @Test func `default directions`() {
        #expect(ShapingEngine.defaultDirectionForScript("latn") == .leftToRight)
        #expect(ShapingEngine.defaultDirectionForScript("arab") == .rightToLeft)
        #expect(ShapingEngine.defaultDirectionForScript("hebr") == .rightToLeft)
    }

    @Test func `shaping forward`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        #expect(result.codeUnitRange == 0 ..< 3)
        #expect(!result.isBackward)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
        #expect(Array(result.glyphAdvances) == [1114.0, 1149.0, 1072.0])
        #expect(result.glyphOffsets.map { $0.x } == [0.0, 0.0, 0.0])
        #expect(Array(result.clusterMap) == [0, 1, 2])
    }

    @Test func `shaping a range`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "xabcx", codeUnitRange: 1 ..< 4)

        #expect(result.codeUnitRange == 1 ..< 4)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
        #expect(result.substring == "abc")
    }

    @Test func `results are equal by the text that was shaped`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "xabcx", codeUnitRange: 1 ..< 4)

        #expect(result == engine.shape(string: "yabcy", codeUnitRange: 1 ..< 4))
        #expect(result != engine.shape(string: "xxabc", codeUnitRange: 2 ..< 5))

        // Both show the missing glyph.
        let x = engine.shape(string: "x", codeUnitRange: 0 ..< 1)
        let y = engine.shape(string: "y", codeUnitRange: 0 ..< 1)
        #expect(Array(x.glyphIDs) == Array(y.glyphIDs))
        #expect(x != y)
    }

    @Test func `shaping a range that splits a surrogate pair`() throws {
        let engine = try makeEngine()

        // Each half is a code unit of its own, so the result has as many as its range.
        for range in [1 ..< 2, 2 ..< 3, 0 ..< 2, 2 ..< 4] {
            let result = engine.shape(string: "a\u{1F44D}b", codeUnitRange: range)

            #expect(result.codeUnitRange == range)
            #expect(result.clusterMap.count == range.count)
            #expect(result.clusterMap.allSatisfy { result.glyphIDs.indices.contains($0) })
        }
    }

    @Test func `missing glyphs`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "a b", codeUnitRange: 0 ..< 3)

        #expect(Array(result.glyphIDs) == [1, 0, 2])
        #expect(Array(result.glyphAdvances) == [1114.0, 908.0, 1149.0])
    }

    @Test func `type size scales advances`() throws {
        let engine = try makeEngine()
        engine.typeSize = 1024.0

        let result = engine.shape(string: "ab", codeUnitRange: 0 ..< 2)
        #expect(Array(result.glyphAdvances) == [557.0, 574.5])
    }

    @Test func `right to left and backward`() throws {
        let engine = try makeEngine()
        engine.writingDirection = .rightToLeft

        // The text is in its logical order, as it is shaped forward. Only the pen moves left.
        let rtl = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        #expect(!rtl.isBackward)
        #expect(Array(rtl.glyphIDs) == [1, 2, 3])
        #expect(Array(rtl.clusterMap) == [0, 1, 2])
        #expect(rtl.makeCaretEdges(caretStops: nil) == [3335.0, 2221.0, 1072.0, 0.0])

        // Backward order reads the text from its end, which a left to right direction flips back.
        engine.writingDirection = .leftToRight
        engine.shapingOrder = .backward

        let backward = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        #expect(backward.isBackward)
        #expect(Array(backward.glyphIDs) == [3, 2, 1])
        #expect(Array(backward.clusterMap) == [2, 1, 0])
    }

    @Test func `caret edges`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        #expect(result.makeCaretEdges(caretStops: nil) == [0.0, 1114.0, 2263.0, 3335.0])

        // Without a caret stop before a cluster, the edge before it is the one after the cluster
        // that comes first.
        #expect(
            result.makeCaretEdges(caretStops: [true, false, true]) == [0.0, 1114.0, 1114.0, 3335.0]
        )
        #expect(
            result.makeCaretEdges(caretStops: [false, true, true]) == [0.0, 0.0, 2263.0, 3335.0]
        )
        #expect(
            result.makeCaretEdges(caretStops: [true, true, false]) == [0.0, 1114.0, 2263.0, 3335.0]
        )
    }

    @Test func `result outlives engine`() throws {
        var engine: ShapingEngine? = try makeEngine()
        let result = engine!.shape(string: "abc", codeUnitRange: 0 ..< 3)
        engine = nil

        #expect(Array(result.glyphIDs) == [1, 2, 3])
    }

    @Test func `result is a value`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)

        // A copy shares the glyphs of Core, and outlives the result that it was copied from.
        var copy: ShapingResult? = result
        #expect(copy == result)

        let glyphs = copy!.glyphIDs
        copy = nil
        #expect(Array(glyphs) == [1, 2, 3])

        // A result that was shaped again is equal to the first one, by what it holds.
        #expect(engine.shape(string: "abc", codeUnitRange: 0 ..< 3) == result)
        #expect(engine.shape(string: "xabc", codeUnitRange: 1 ..< 4).glyphIDs.count == 3)
        #expect(engine.shape(string: "xabc", codeUnitRange: 1 ..< 4) != result)
        #expect(engine.shape(string: "abd", codeUnitRange: 0 ..< 3) != result)
        #expect(engine.shape(string: "ab", codeUnitRange: 0 ..< 2) != result)

        engine.writingDirection = .rightToLeft
        #expect(engine.shape(string: "abc", codeUnitRange: 0 ..< 3) != result)
    }

    @Test func `result is used from many threads`() throws {
        let engine = try makeEngine()
        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        let wrong = FailureCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let copy = result
            wrong.record(
                Array(copy.glyphIDs) == [1, 2, 3]
                    && copy.glyphAdvances.reduce(0, +) == 3335.0
                    && copy.makeCaretEdges(caretStops: nil).count == 4
            )
        }

        #expect(wrong.value == 0)
    }

    @Test func features() throws {
        let engine = try makeEngine()
        engine.openTypeFeatures = ["kern": 0, "liga": 1]

        let result = engine.shape(string: "abc", codeUnitRange: 0 ..< 3)
        #expect(Array(result.glyphIDs) == [1, 2, 3])
    }
}
