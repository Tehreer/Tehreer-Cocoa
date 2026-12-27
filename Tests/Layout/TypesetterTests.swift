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


import Testing
import UIKit
@testable import TehreerCocoa

/// Tests of the typesetter, the lines and the frames that come from Core. In the test font, the
/// glyphs 'a', 'b' and 'c' are 1114, 1149 and 1072 units wide at a type size of 2048, and any other
/// character, such as the space, shows the missing glyph that is 908 units wide. The ascent is 1900
/// and the descent 500.
struct TypesetterTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    private func makeTypesetter(_ string: String, paragraphStyle: NSParagraphStyle? = nil) -> Typesetter {
        let text = NSMutableAttributedString(string: string)
        if let style = paragraphStyle {
            text.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: text.length))
        }

        return Typesetter(text: text, defaultAttributes: [.typeface(typeface), .typeSize(2048.0)])
    }

    private func makeResolver(_ typesetter: Typesetter, width: CGFloat, height: CGFloat = 100000.0) -> FrameResolver {
        let resolver = FrameResolver()
        resolver.typesetter = typesetter
        resolver.frameWidth = width
        resolver.frameHeight = height

        return resolver
    }

    @Test func `simple line`() {
        let typesetter = makeTypesetter("abc")
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.codeUnitRange == 0 ..< 3)
        #expect(line.width == 3335.0)
        #expect(line.ascent == 1900.0)
        #expect(line.descent == 500.0)
        #expect(line.runs.count == 1)

        let run = line.runs[0]
        #expect(run.typeface === typeface)
        #expect(Array(run.glyphIDs) == [1, 2, 3])
        #expect(Array(run.glyphAdvances) == [1114.0, 1149.0, 1072.0])
        #expect(Array(run.clusterMap) == [0, 1, 2])
        #expect(!run.isBackward)
        #expect(run.scaleX == 1.0)
        #expect(run.scaleY == 1.0)
        #expect(run.distance(forCodeUnitAt: 2) == 2263.0)
        #expect(run.indexOfCodeUnit(at: 1200.0) == 1)
    }

    @Test func `substrings are the text of the frame, its lines and runs`() throws {
        let typesetter = makeTypesetter("abc abc")
        let frame = try #require(
            makeResolver(typesetter, width: 4500.0).makeFrame(codeUnitRange: 0 ..< 7)
        )

        #expect(frame.substring == "abc abc")
        #expect(frame.lines.map { $0.substring } == ["abc ", "abc"])

        for line in frame.lines {
            #expect(line.runs.map { $0.substring }.joined() == line.substring)
        }
    }

    @Test func `the run of a token has a substring though its range is not in the text`() throws {
        let line = makeTypesetter("ab").makeTruncatedLine(
            codeUnitRange: 0 ..< 2,
            extent: 10.0,
            breakMode: .character,
            truncationPlace: .end,
            tokenString: "cccc"
        )
        let run = try #require(line.runs.last)

        #expect(run.codeUnitRange == 0 ..< 4)
        #expect(run.substring == "ab")
        #expect(line.substring == "ab")
    }

    @Test func `the text around a line does not count in its equality`() throws {
        func line(
            of string: String,
            _ range: Range<Int>,
            extent: CGFloat = 9000.0
        ) -> ComposedLine {
            return makeTypesetter(string).makeTruncatedLine(
                codeUnitRange: range,
                extent: extent,
                breakMode: .character,
                truncationPlace: .end,
                tokenString: nil
            )
        }

        #expect(line(of: "abc abc", 4 ..< 7) == line(of: "cbc abc", 4 ..< 7))
        #expect(line(of: "abc abc", 4 ..< 7).runs[0] == line(of: "cbc abc", 4 ..< 7).runs[0])
        #expect(line(of: "abc abc", 0 ..< 3) != line(of: "cbc abc", 0 ..< 3))
        #expect(line(of: "abc abc", 0 ..< 3) != line(of: "abc abc", 4 ..< 7))

        let truncated = line(of: "abc abcabc", 4 ..< 10, extent: 5500.0)
        #expect(truncated.isTruncated)
        #expect(truncated == line(of: "abc abcabc", 4 ..< 10, extent: 5500.0))

        // The missing glyph stands for any character that the font does not have.
        #expect(line(of: "x", 0 ..< 1) != line(of: "y", 0 ..< 1))
        #expect(line(of: "x", 0 ..< 1).runs[0] != line(of: "y", 0 ..< 1).runs[0])

        func frame(of string: String) throws -> ComposedFrame {
            let resolver = makeResolver(makeTypesetter(string), width: 4500.0)
            return try #require(resolver.makeFrame(codeUnitRange: 4 ..< 11))
        }
        try #expect(frame(of: "abc abc abc") == frame(of: "cbc abc abc"))
        try #expect(frame(of: "abc abc abc") != frame(of: "abc abc abb"))
    }

    @Test func `line is a value that outlives the typesetter`() throws {
        var line: ComposedLine?

        do {
            line = makeTypesetter("abc").makeSimpleLine(codeUnitRange: 0 ..< 3)
        }

        // The line keeps what it needs to find its typeface after the typesetter is gone, and the
        // copies of it make and share the runs, even when they are first asked on many threads.
        let copy = try #require(line)
        line = nil

        #expect(copy.codeUnitRange == 0 ..< 3)
        #expect(copy.width == 3335.0)

        let failures = FailureCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = copy
            let runs = local.runs

            failures.record(
                runs.count == 1
                    && Array(runs[0].glyphIDs) == [1, 2, 3]
                    && local.distance(forCodeUnitAt: 2) == 2263.0
            )
        }

        #expect(failures.value == 0)
    }

    @Test func `run is a value that outlives the line`() throws {
        var run: GlyphRun?

        do {
            let line = makeTypesetter("abc").makeSimpleLine(codeUnitRange: 0 ..< 3)
            run = line.runs[0]
        }

        // The run keeps its glyphs, and what it needs to find its typeface, after the line and the
        // typesetter that made it are gone.
        let copy = try #require(run)
        run = nil

        #expect(copy.typeface === typeface)
        #expect(Array(copy.glyphIDs) == [1, 2, 3])
        #expect(copy.codeUnitRange == 0 ..< 3)
        #expect(copy.distance(forCodeUnitAt: 2) == 2263.0)

        let failures = FailureCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = copy

            failures.record(
                Array(local.glyphIDs) == [1, 2, 3]
                    && local.indexOfCodeUnit(at: 1200.0) == 1
                    && local.glyphAdvances.reduce(0, +) == 3335.0
            )
        }

        #expect(failures.value == 0)
    }

    @Test func `run glyph collections feed renderer`() {
        let typesetter = makeTypesetter("abc")
        let run = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3).runs[0]

        let renderer = Renderer()
        renderer.typeface = typeface
        renderer.typeSize = 100.0

        // The collections of the run are read from Core, the arrays are copied.
        let fromRun = renderer.computeInkBox(
            forGlyphs: run.glyphIDs,
            offsets: run.glyphOffsets,
            advances: run.glyphAdvances
        )
        let fromArrays = renderer.computeInkBox(
            forGlyphs: Array(run.glyphIDs),
            offsets: Array(run.glyphOffsets),
            advances: Array(run.glyphAdvances)
        )

        #expect(fromRun == fromArrays)
        #expect(!fromRun.isEmpty)
        #expect(run.glyphOffsets.count == 3)
        #expect(run.glyphIDs[1 ..< 3].map { $0 } == [2, 3])
    }

    @Test func `line distances`() {
        let typesetter = makeTypesetter("abc")
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.distance(forCodeUnitAt: 1) == 1114.0)
        #expect(line.indexOfCodeUnit(at: 1000.0) == 1)
        #expect(line.visualEdges(forCodeUnitRange: 1 ..< 3) == [1114.0, 3335.0])
        #expect(line.visualEdges(forCodeUnitRange: 1 ..< 1) == [])
        #expect(
            line.penOffset(forFlushFactor: 1.0, flushExtent: 5000.0) == CGFloat(5000.0 - 3335.0)
        )
    }

    @Test func `cluster start at distance`() {
        let typesetter = makeTypesetter("abc")
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.clusterStart(forCodeUnitAt: 0.0) == 0)
        #expect(line.clusterStart(forCodeUnitAt: 1500.0) == 1)
        #expect(line.clusterStart(forCodeUnitAt: -10.0) == nil)
        #expect(line.clusterStart(forCodeUnitAt: 5000.0) == nil)
        #expect(line.clusterStart(forCodeUnitAt: .nan) == nil)
    }

    @Test func breaks() {
        let typesetter = makeTypesetter("abc abc")

        #expect(typesetter.suggestForwardBreak(
            inCodeUnitRange: 0 ..< 7,
            extent: 3500.0,
            breakMode: .line
        ) == 4)
        // A whitespace at the end of a line takes no room, so the space still goes in it.
        #expect(typesetter.suggestForwardBreak(
            inCodeUnitRange: 0 ..< 7,
            extent: 3500.0,
            breakMode: .character
        ) == 4)
        #expect(typesetter.suggestForwardBreak(
            inCodeUnitRange: 0 ..< 7,
            extent: 2000.0,
            breakMode: .character
        ) == 1)
        #expect(typesetter.suggestBackwardBreak(
            inCodeUnitRange: 0 ..< 7,
            extent: 3500.0,
            breakMode: .line
        ) == 4)
    }

    @Test func `truncated line`() {
        let typesetter = makeTypesetter("abcabc")

        // The token is the three dots, as the font has no ellipsis.
        let end = typesetter.makeTruncatedLine(codeUnitRange: 0 ..< 6, extent: 6000.0,
                                               breakMode: .character, truncationPlace: .end,
                                               tokenString: nil)
        #expect(end.width == CGFloat(1114.0 + 1149.0 + 3.0 * 908.0))

        let custom = typesetter.makeTruncatedLine(codeUnitRange: 0 ..< 6, extent: 3500.0,
                                                  breakMode: .character, truncationPlace: .end,
                                                  tokenString: "c")
        #expect(custom.width == CGFloat(1114.0 + 1149.0 + 1072.0))
        // A truncated line covers the whole range, as the cut out text belongs to it.
        #expect(custom.codeUnitRange == 0 ..< 6)
    }

    @Test func `justified line`() {
        let typesetter = makeTypesetter("a b")
        let line = typesetter.makeJustifiedLine(codeUnitRange: 0 ..< 3, justificationFactor: 1.0,
                                                justificationExtent: 4000.0)

        expectClose(line.width, 4000.0, within: 0.01)
    }

    @Test func `resolver properties are read from Core`() {
        let resolver = FrameResolver()

        #expect(!resolver.fitsHorizontally)
        #expect(!resolver.fitsVertically)
        #expect(resolver.textAlignment == .leading)
        #expect(resolver.verticalAlignment == .top)
        #expect(resolver.truncationMode == .line)
        #expect(resolver.truncationPlace == .end)
        #expect(!resolver.isTruncationEnabled)
        #expect(!resolver.isJustificationEnabled)
        #expect(resolver.justificationLevel == 1.0)
        #expect(resolver.maxLines == nil)
        #expect(resolver.extraLineSpacing == 0.0)
        #expect(resolver.lineHeightMultiplier == 1.0)

        resolver.frameWidth = 100.0
        resolver.frameHeight = 50.0
        resolver.fitsHorizontally = true
        resolver.fitsVertically = true
        resolver.textAlignment = .trailing
        resolver.verticalAlignment = .bottom
        resolver.truncationMode = .character
        resolver.truncationPlace = .middle
        resolver.isTruncationEnabled = true
        resolver.isJustificationEnabled = true
        resolver.justificationLevel = 0.5
        resolver.maxLines = 3
        resolver.extraLineSpacing = 2.0
        resolver.lineHeightMultiplier = 1.5

        #expect(resolver.frameWidth == 100.0)
        #expect(resolver.frameHeight == 50.0)
        #expect(resolver.fitsHorizontally)
        #expect(resolver.fitsVertically)
        #expect(resolver.textAlignment == .trailing)
        #expect(resolver.verticalAlignment == .bottom)
        #expect(resolver.truncationMode == .character)
        #expect(resolver.truncationPlace == .middle)
        #expect(resolver.isTruncationEnabled)
        #expect(resolver.isJustificationEnabled)
        #expect(resolver.justificationLevel == 0.5)
        #expect(resolver.maxLines == 3)
        #expect(resolver.extraLineSpacing == 2.0)
        #expect(resolver.lineHeightMultiplier == 1.5)

        resolver.maxLines = nil
        #expect(resolver.maxLines == nil)
    }

    @Test func `frame wraps lines`() throws {
        let typesetter = makeTypesetter("abc abc")
        let resolver = makeResolver(typesetter, width: 3500.0)
        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 7))

        #expect(frame.lines.count == 2)
        #expect(frame.lines[0].codeUnitRange == 0 ..< 4)
        #expect(frame.lines[1].codeUnitRange == 4 ..< 7)
        #expect(frame.lines[0].origin.y == 1900.0)
        #expect(frame.lines[1].origin.y == CGFloat(2400.0 + 1900.0))
        #expect(frame.codeUnitRange == 0 ..< 7)

        #expect(frame.indexOfLine(forCodeUnitAt: 2) == 0)
        #expect(frame.indexOfLine(forCodeUnitAt: 5) == 1)
        // The end of the frame belongs to the last line.
        #expect(frame.indexOfLine(forCodeUnitAt: 7) == 1)
        #expect(frame.indexOfLine(at: CGPoint(x: 10.0, y: 3000.0)) == 1)

        #expect(frame.clusterStart(forCodeUnitAt: CGPoint(x: 10.0, y: 3000.0)) == 4)
        #expect(frame.clusterStart(forCodeUnitAt: CGPoint(x: 1500.0, y: 3000.0)) == 5)
        #expect(frame.clusterStart(forCodeUnitAt: CGPoint(x: -10.0, y: 3000.0)) == nil)
        #expect(frame.clusterStart(forCodeUnitAt: CGPoint(x: 10.0, y: -3000.0)) == nil)
    }

    @Test func `frame alignment and style`() throws {
        let style = NSMutableParagraphStyle()
        style.alignment = .right
        style.firstLineHeadIndent = 100.0

        let typesetter = makeTypesetter("abc", paragraphStyle: style)
        let resolver = makeResolver(typesetter, width: 5000.0)
        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))

        // The line is flush right, within the width that is left after the indent.
        expectClose(frame.lines[0].origin.x, 100.0 + (4900.0 - 3335.0), within: 0.01)
    }

    @Test func `frame truncation`() throws {
        let typesetter = makeTypesetter("abc abc")
        let resolver = makeResolver(typesetter, width: 6000.0, height: 2400.0)
        resolver.truncationMode = .character
        resolver.truncationPlace = .end
        resolver.isTruncationEnabled = true

        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 7))
        #expect(frame.lines.count == 1)
        #expect(frame.codeUnitRange == 0 ..< 7)
        #expect(frame.lines[0].width == CGFloat(1114.0 + 1149.0 + 3.0 * 908.0))
    }

    @Test func `selection path`() throws {
        let typesetter = makeTypesetter("abc abc")
        let resolver = makeResolver(typesetter, width: 4300.0)
        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 7))

        let single = frame.selectionPath(forCodeUnitRange: 1 ..< 2)
        #expect(single.boundingBox == CGRect(x: 1114.0, y: 0.0, width: 1149.0, height: 2400.0))

        // The selection over two lines has the padding of the first one too.
        let spanning = frame.selectionPath(forCodeUnitRange: 2 ..< 6)
        #expect(spanning.boundingBox.minX == 0.0)
        #expect(spanning.boundingBox.maxX == 4300.0)
        #expect(spanning.boundingBox.height == 4800.0)

        #expect(frame.selectionPath(forCodeUnitRange: 2 ..< 2).isEmpty)
    }

    @Test func `replacements are laid out`() throws {
        final class Box: TextReplacement {
            var ascent: CGFloat { 3000.0 }
            var descent: CGFloat { 100.0 }
            var leading: CGFloat { 0.0 }
            var width: CGFloat { 700.0 }
            func draw(in context: CGContext) { }
        }

        let box = Box()
        let text = NSMutableAttributedString(string: "a\u{FFFC}b")
        text.addAttribute(.replacement, value: box, range: NSRange(location: 1, length: 1))

        let typesetter = Typesetter(text: text, defaultAttributes: [.typeface(typeface), .typeSize(2048.0)])
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.width == CGFloat(1114.0 + 700.0 + 1149.0))
        #expect(line.ascent == 3000.0)
        #expect(line.runs.count == 3)
        #expect(line.runs[1].replacement === box)
        #expect(line.runs[0].replacement == nil)
    }

    @Test func `foreground color splits runs`() throws {
        let text = NSMutableAttributedString(string: "abc")
        text.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 1, length: 1))

        let typesetter = Typesetter(text: text, defaultAttributes: [.typeface(typeface), .typeSize(2048.0)])
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.runs.map { $0.codeUnitRange } == [0 ..< 1, 1 ..< 2, 2 ..< 3])
    }

    @Test func `lines outlive the typesetter`() throws {
        var typesetter: Typesetter? = makeTypesetter("abc")
        let line = typesetter!.makeSimpleLine(codeUnitRange: 0 ..< 3)
        typesetter = nil

        #expect(line.width == 3335.0)
        #expect(line.runs[0].typeface === typeface)
    }

    /// Draws the two lines that a cluster is split between, which makes each run hold only a part
    /// of the cluster. The edge clusters are positioned outside of the run, so this used to trap.
    private func drawSplitCluster(_ string: String, splitAt split: Int, length: Int) throws {
        let text = NSAttributedString(string: string)
        let typesetter = Typesetter(text: text, defaultAttributes: [.typeface(typeface), .typeSize(40.0)])
        let lines = [typesetter.makeSimpleLine(codeUnitRange: 0 ..< split),
                     typesetter.makeSimpleLine(codeUnitRange: split ..< length)]

        let run = try #require(lines[0].runs.first)
        #expect(run.startExtraLength > 0 || run.endExtraLength > 0)

        let renderer = Renderer()
        var pixels = [UInt8](repeating: 0xFF, count: 200 * 100 * 4)

        try pixels.withUnsafeMutableBytes { (bytes) in
            let context = try #require(CGContext(
                data: bytes.baseAddress,
                width: 200,
                height: 100,
                bitsPerComponent: 8,
                bytesPerRow: 200 * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            for line in lines {
                context.saveGState()
                context.translateBy(x: 20.0, y: 50.0)
                line.draw(with: renderer, in: context)
                context.restoreGState()
            }
        }
    }

    @Test func `draws split cluster in left to right run`() throws {
        // The combining mark is in the cluster of its base, and the lines cut it off.
        try drawSplitCluster("a\u{0301}b", splitAt: 1, length: 3)
    }

    @Test func `draws split cluster in right to left run`() throws {
        try drawSplitCluster("\u{05D0}\u{0301}\u{05D1}", splitAt: 1, length: 3)
    }
}
