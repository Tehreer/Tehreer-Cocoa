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
import UIKit
@testable import TehreerCocoa

/// Tests of the drawing of runs, lines and frames, which is done by Core through the callbacks of
/// the renderer. In the test font, the glyphs 'a', 'b' and 'c' are 1114, 1149 and 1072 units wide
/// at a type size of 2048.
struct DrawTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    private func makeTypesetter(_ attributes: [NSAttributedString.Key: Any] = [:]) -> Typesetter {
        let text = NSAttributedString(string: "abc", attributes: attributes)

        return Typesetter(
            text: text,
            defaultAttributes: [.typeface(typeface), .typeSize(100.0)]
        )
    }

    private func makeRenderer() -> Renderer {
        let renderer = Renderer()
        renderer.typeface = typeface
        renderer.typeSize = 100.0

        return renderer
    }

    /// Draws on a white bitmap with its y axis pointing downward and returns its RGBA pixels.
    private func draw(width: Int = 200, height: Int = 200, body: (CGContext) -> Void) throws -> [UInt8] {
        var pixels = [UInt8](repeating: 0xFF, count: width * height * 4)

        try pixels.withUnsafeMutableBytes { (bytes) in
            let context = try #require(CGContext(
                data: bytes.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))

            context.translateBy(x: 0.0, y: CGFloat(height))
            context.scaleBy(x: 1.0, y: -1.0)

            body(context)
        }

        return pixels
    }

    private func pixel(_ pixels: [UInt8], x: Int, y: Int, width: Int = 200) -> (r: UInt8, g: UInt8, b: UInt8) {
        let index = (y * width + x) * 4

        return (pixels[index], pixels[index + 1], pixels[index + 2])
    }

    private func inkCount(_ pixels: [UInt8]) -> Int {
        return stride(from: 0, to: pixels.count, by: 4).filter {
            pixels[$0] != 0xFF || pixels[$0 + 1] != 0xFF || pixels[$0 + 2] != 0xFF
        }.count
    }

    @Test func `run attributes`() {
        // Given
        let typesetter = makeTypesetter([
            .backgroundColor: UIColor.red,
            .underlineStyle: 1,
            .strikethroughStyle: 1,
            .underlineColor: UIColor.blue,
            .foregroundColor: UIColor.green,
        ])
        let plainTypesetter = makeTypesetter()

        // When
        let run = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3).runs[0]
        let plain = plainTypesetter.makeSimpleLine(codeUnitRange: 0 ..< 3).runs[0]

        // Then
        #expect(run.backgroundColor == UIColor.red)
        #expect(run.hasUnderline)
        #expect(run.hasStrikethrough)
        #expect(run.decorationColor == UIColor.blue)
        #expect(run.foregroundColor == UIColor.green)

        #expect(plain.backgroundColor == nil)
        #expect(!plain.hasUnderline)
        #expect(!plain.hasStrikethrough)
        #expect(plain.decorationColor == nil)
        #expect(plain.foregroundColor == nil)
    }

    @Test func `line background`() throws {
        // Given
        let line = makeTypesetter([.backgroundColor: UIColor.red])
            .makeSimpleLine(codeUnitRange: 0 ..< 3)
        let renderer = makeRenderer()

        // When
        let pixels = try draw { (context) in
            line.draw(with: renderer, in: context, at: CGPoint(x: 10.0, y: line.ascent + 10.0))
        }

        // Then
        // A point at the far right of the line is not covered by a glyph, so it is background.
        let background = pixel(pixels, x: 10 + Int(line.width) - 2, y: 10 + Int(line.height / 2))
        #expect(background.r == 0xFF)
        #expect(background.g == 0x00)
        #expect(background.b == 0x00)

        // Nothing is drawn outside of the line.
        #expect(pixel(pixels, x: 2, y: 2).g == 0xFF)
    }

    @Test func `decorations and ink box`() throws {
        // Given
        let renderer = makeRenderer()
        let plain = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3)
        let underlined = makeTypesetter([.underlineStyle: 1]).makeSimpleLine(codeUnitRange: 0 ..< 3)

        // When
        let first = try draw { (context) in
            plain.draw(with: renderer, in: context, at: CGPoint(x: 10.0, y: plain.ascent + 10.0))
        }
        let second = try draw { (context) in
            underlined.draw(
                with: renderer,
                in: context,
                at: CGPoint(x: 10.0, y: underlined.ascent + 10.0)
            )
        }
        let box = plain.computeInkBox(with: renderer)
        let runBox = plain.runs[0].computeInkBox(with: renderer)

        // Then
        #expect(inkCount(first) > 0)
        #expect(inkCount(second) > inkCount(first))

        #expect(!box.isNull)
        #expect(box.width > 0.0)
        expectClose(runBox.width, box.width, within: 1.0)
    }

    @Test func `frame draw`() throws {
        // Given
        let resolver = FrameResolver()
        resolver.typesetter = makeTypesetter()
        resolver.frameWidth = 100.0
        resolver.frameHeight = 1000.0

        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))
        try #require(frame.lines.count > 1)

        let renderer = makeRenderer()

        // When
        let pixels = try draw { (context) in
            frame.draw(with: renderer, in: context, at: CGPoint(x: 10.0, y: 10.0))
        }

        // Then
        #expect(inkCount(pixels) > 0)
    }

    @Test func `the lines of a frame are drawn at their origins from the point`() throws {
        // Given
        let resolver = FrameResolver()
        resolver.typesetter = makeTypesetter()
        resolver.frameWidth = 100.0
        resolver.frameHeight = 1000.0

        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))
        try #require(frame.lines.count > 1)

        let renderer = makeRenderer()
        let point = CGPoint(x: 10.0, y: 10.0)

        // When
        let whole = try draw { (context) in
            frame.draw(with: renderer, in: context, at: point)
        }
        let separate = try draw { (context) in
            for line in frame.lines {
                line.draw(with: renderer, in: context, at: point)
            }
        }

        // Then
        #expect(inkCount(whole) > 0)
        #expect(whole == separate)
    }

    @Test func `a run is drawn at the point without its origin`() throws {
        // Given
        let line = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3)
        let run = line.runs[0]
        let renderer = makeRenderer()
        let point = CGPoint(x: 10.0, y: line.ascent + 10.0)

        // When
        let first = try draw { (context) in
            run.draw(with: renderer, in: context, at: point)
        }
        let second = try draw { (context) in
            context.translateBy(x: point.x, y: point.y)
            run.draw(with: renderer, in: context, at: .zero)
        }
        let whole = try draw { (context) in
            line.draw(with: renderer, in: context, at: point)
        }

        // Then
        #expect(inkCount(first) > 0)
        #expect(first == second)
        #expect(first == whole)
    }

    private func drawLine(with renderer: Renderer) throws -> [UInt8] {
        let line = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3)

        return try draw { (context) in
            line.draw(with: renderer, in: context, at: CGPoint(x: 10.0, y: line.ascent + 10.0))
        }
    }

    /// Counts the pixels with a blue tint. A blue shadow is blended with the background, so it is
    /// found by its tint.
    private func bluishCount(_ pixels: [UInt8]) -> Int {
        return stride(from: 0, to: pixels.count, by: 4).filter {
            pixels[$0 + 2] > pixels[$0] &+ 30 && pixels[$0] < 0xFF
        }.count
    }

    private func addShadow(to renderer: Renderer) {
        renderer.shadowRadius = 2.0
        renderer.shadowDx = 6.0
        renderer.shadowDy = 6.0
        renderer.shadowColor = .blue
    }

    @Test func `no shadow is drawn by default`() throws {
        // Given
        let renderer = makeRenderer()
        renderer.foregroundColor = .red

        // When
        let pixels = try drawLine(with: renderer)

        // Then
        #expect(bluishCount(pixels) == 0)
    }

    @Test func `shadow is drawn by Core`() throws {
        // Given
        let renderer = makeRenderer()
        renderer.foregroundColor = .red
        addShadow(to: renderer)

        // When
        let pixels = try drawLine(with: renderer)

        // Then
        #expect(bluishCount(pixels) > 0)
    }

    @Test func `the scope of a shadow ends with the draw call`() throws {
        // Given
        let renderer = makeRenderer()
        renderer.foregroundColor = .red
        addShadow(to: renderer)
        _ = try drawLine(with: renderer)

        // When
        renderer.shadowRadius = 0.0
        let pixels = try drawLine(with: renderer)

        // Then
        #expect(bluishCount(pixels) == 0)
    }

    @Test func `stroke style`() throws {
        // Given
        let line = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3)
        let renderer = makeRenderer()
        renderer.strokeColor = .blue
        renderer.drawStyle = .stroke

        // When
        let pixels = try draw { (context) in
            line.draw(with: renderer, in: context, at: CGPoint(x: 10.0, y: line.ascent + 10.0))
        }

        // Then
        // The outlines are blue, and the insides of the glyphs are left empty.
        #expect(stride(from: 0, to: pixels.count, by: 4).contains {
            pixels[$0] < 0x40 && pixels[$0 + 1] < 0x40 && pixels[$0 + 2] > 0xC0
        })
    }

    @Test func `font features and language`() {
        // Given
        let features: Set = [FontFeature(tag: "liga", value: 0)]
        let text = NSAttributedString(
            string: "abc",
            attributes: [.fontFeatures: features, .language: "ur-PK"]
        )
        let typesetter = Typesetter(
            text: text,
            defaultAttributes: [.typeface(typeface), .typeSize(100.0)]
        )

        // When
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3)
        let urdu = ShapingEngine.languageTag(forName: "ur-PK")
        let unnamed = ShapingEngine.languageTag(forName: "")

        // Then
        #expect(line.runs.count == 1)
        #expect(typesetter.attribute(.fontFeatures, forCodeUnitAt: 0) == .fontFeatures(features))
        #expect(urdu == "URD ")
        #expect(unnamed == "dflt")
    }

    @Test func `simple line with layout width`() {
        // Given
        let typesetter = makeTypesetter()

        // When
        let line = typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3, layoutWidth: 500.0)

        // Then
        #expect(line.codeUnitRange == 0 ..< 3)
        #expect(!line.isTruncated)
    }

    @Test func `the default glyph cache has a capacity of 8 MB`() {
        // When
        let cache = GlyphCache.default

        // Then
        #expect(cache.capacity == 8 * 1024 * 1024)
    }

    @Test func `glyph cache keeps the images of a renderer`() throws {
        // Given
        let cache = try #require(GlyphCache(capacity: 1024 * 1024))
        let renderer = makeRenderer()
        renderer.glyphCache = cache

        // When
        _ = renderer.glyphImage(forGlyph: 1)?.layer

        // Then
        #expect(cache.capacity == 1024 * 1024)
        #expect(cache.size > 0)
    }

    @Test func `glyph cache is empty after it is cleared`() throws {
        // Given
        let cache = try #require(GlyphCache(capacity: 1024 * 1024))
        let renderer = makeRenderer()
        renderer.glyphCache = cache
        _ = renderer.glyphImage(forGlyph: 1)?.layer
        try #require(cache.size > 0)

        // When
        cache.clear()

        // Then
        #expect(cache.size == 0)
    }

    @Test func `the size of the glyph cache includes the layer of a glyph`() throws {
        // Given
        let cache = try #require(GlyphCache(capacity: 1024 * 1024))
        let renderer = makeRenderer()
        renderer.glyphCache = cache

        let image = try #require(renderer.glyphImage(forGlyph: 1))
        let size = cache.size
        try #require(size > 0)

        // When
        // The cache sees the layer when the glyph is asked for again.
        let layer = image.layer
        _ = renderer.glyphImage(forGlyph: 1)

        // Then
        #expect(layer != nil)
        #expect(cache.size == size + image.width * image.height)
    }

    @Test func `drawn glyphs stay within the capacity of the glyph cache`() throws {
        // Given
        let cache = try #require(GlyphCache(capacity: 16 * 1024))
        let renderer = makeRenderer()
        renderer.glyphCache = cache
        let line = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3)

        // When
        let pixels = try draw { (context) in
            context.translateBy(x: 10.0, y: line.ascent + 10.0)

            for size in 1 ... 30 {
                renderer.typeSize = CGFloat(size * 4)
                line.draw(with: renderer, in: context, at: .zero)
                renderer.drawGlyphs(
                    in: context,
                    glyphIDs: [1, 2, 3],
                    offsets: [.zero, .zero, .zero],
                    advances: [10.0, 10.0, 10.0]
                )
            }
        }

        // Then
        #expect(inkCount(pixels) > 0)
        #expect(cache.size > 0)
        #expect(cache.size <= cache.capacity)
    }

    @Test func `a frame is first drawn by many threads at once`() throws {
        // Given
        let resolver = FrameResolver()
        resolver.typesetter = makeTypesetter([.backgroundColor: UIColor.red, .underlineStyle: 1])
        resolver.frameWidth = 100.0
        resolver.frameHeight = 1000.0

        @Sendable func drawn(_ frame: ComposedFrame) throws -> [UInt8] {
            return try draw { (context) in
                frame.draw(with: makeRenderer(), in: context, at: CGPoint(x: 10.0, y: 10.0))
            }
        }

        let expected = try drawn(#require(resolver.makeFrame(codeUnitRange: 0 ..< 3)))
        try #require(inkCount(expected) > 0)

        for _ in 0 ..< 20 {
            let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))
            let failures = FailureCounter()

            // When
            DispatchQueue.concurrentPerform(iterations: 8) { _ in
                failures.record((try? drawn(frame)) == expected)
            }

            // Then
            #expect(failures.value == 0)
        }
    }

    @Test func `slices of the glyphs of a run are drawn as they are`() throws {
        // Given
        let run = makeTypesetter().makeSimpleLine(codeUnitRange: 0 ..< 3).runs[0]
        let renderer = makeRenderer()
        let range = 1 ..< 3
        let expected = renderer.computeInkBox(
            forGlyphs: Array(run.glyphIDs)[range],
            offsets: Array(run.glyphOffsets)[range],
            advances: Array(run.glyphAdvances)[range]
        )

        // When
        let box = renderer.computeInkBox(
            forGlyphs: run.glyphIDs[range],
            offsets: run.glyphOffsets[range],
            advances: run.glyphAdvances[range]
        )

        // Then
        #expect(box == expected)
        #expect(box.width > 0.0)
        #expect(box.width < run.computeInkBox(with: renderer).width)
    }
}
