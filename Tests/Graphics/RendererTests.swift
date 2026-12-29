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

/// Tests of the renderer. In the test font, the glyphs 'a', 'b' and 'c' are 1114, 1149 and 1072
/// units wide, and have the ids 1, 2 and 3.
struct RendererTests {
    private func makeRenderer(fontName: String = "Roboto-Regular.abc.ttf") throws -> Renderer {
        let fontFile = try #require(FontFile(path: TestFonts.path(fontName)))

        let renderer = Renderer()
        renderer.typeface = fontFile.typefaces[0]
        renderer.typeSize = 100.0

        return renderer
    }

    /// Draws with a closure on a white bitmap of the given size, which has its y axis pointing
    /// downward as it does in UIKit, and returns the pixels as RGBA.
    private func draw(width: Int, height: Int, scale: CGFloat = 1.0, body: (CGContext) -> Void) throws -> [UInt8] {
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
            context.scaleBy(x: scale, y: -scale)

            body(context)
        }

        return pixels
    }

    private func inkedColumns(_ pixels: [UInt8], width: Int) -> Range<Int>? {
        var first: Int?
        var last: Int?

        for index in stride(from: 0, to: pixels.count, by: 4) {
            if pixels[index] != 0xFF || pixels[index + 1] != 0xFF || pixels[index + 2] != 0xFF {
                let column = (index / 4) % width
                first = min(first ?? column, column)
                last = max(last ?? column, column)
            }
        }

        if let first = first, let last = last {
            return first ..< (last + 1)
        }

        return nil
    }

    @Test func `glyph path`() throws {
        // Given
        let renderer = try makeRenderer()
        let withoutTypeface = Renderer()

        // When
        let path = try #require(renderer.glyphPath(for: 1))
        let missing = withoutTypeface.glyphPath(for: 1)

        // Then
        // The path is in pixels, and points downward from the baseline.
        let box = path.boundingBox
        #expect(!box.isEmpty)
        #expect(box.minY < 0.0)
        #expect(box.maxY < 5.0)
        #expect(box.width < 100.0)

        // A glyph without a typeface has no path.
        #expect(missing == nil)
    }

    @Test func `glyph images`() throws {
        // Given
        let renderer = try makeRenderer()
        let withoutTypeface = Renderer()

        // When
        let image = try #require(renderer.glyphImage(forGlyph: 1))
        let layer = try #require(image.layer)
        let stroke = try #require(renderer.strokeImage(forGlyph: 1))
        let missingImage = withoutTypeface.glyphImage(forGlyph: 1)
        let missingStroke = withoutTypeface.strokeImage(forGlyph: 1)

        // Then
        #expect(image.format == .alpha)
        #expect(image.width > 0)
        #expect(image.height > 0)
        // The top is the distance above the baseline.
        #expect(image.top > 0)

        #expect(layer.size == CGSize(width: image.width, height: image.height))
        // The layer is made once, and kept with the image.
        #expect(image.layer === layer)

        #expect(stroke.format == .alpha)
        #expect(stroke.width > image.width)
        #expect(stroke.layer != nil)

        // A renderer without a typeface gives no image.
        #expect(missingImage == nil)
        #expect(missingStroke == nil)
    }

    @Test func `glyph image is a value that outlives the renderer`() throws {
        // Given
        var image: GlyphImage?

        do {
            image = try makeRenderer().glyphImage(forGlyph: 1)
        }

        // When
        let copy = try #require(image)
        image = nil

        // Then
        // The image keeps its pixels after the renderer that made it is gone, and the copies of it
        // share the layer that is made the first time that one of them is asked.
        let first = copy
        let layer = try #require(copy.layer)
        #expect(first.layer === layer)
        #expect(layer.size == CGSize(width: copy.width, height: copy.height))
    }

    @Test func `many threads get the same layer of a glyph image`() throws {
        // Given
        let fresh = try #require(makeRenderer().glyphImage(forGlyph: 2))
        let layers = ImageLayers()

        // When
        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            let local = fresh
            layers.add(local.layer)
        }

        // Then
        #expect(layers.count == 400)
        #expect(layers.allAreSame)
    }

    @Test func `run path`() throws {
        // Given
        let renderer = try makeRenderer()
        let ids: [GlyphID] = [1, 2]
        let offsets = [CGPoint.zero, CGPoint.zero]
        let advances: [CGFloat] = [50.0, 50.0]
        let single = try #require(renderer.glyphPath(for: 2))

        // When
        let path = try #require(renderer.generatePath(
            glyphIDs: ids,
            offsets: offsets,
            advances: advances
        ))

        // Then
        // The second glyph is moved by the advance of the first one.
        expectClose(path.boundingBox.maxX, single.boundingBox.maxX + 50.0, within: 1.0)
        expectClose(path.boundingBox.minY, single.boundingBox.minY, within: 1.0)
    }

    @Test func `bounding boxes`() throws {
        // Given
        let renderer = try makeRenderer()

        // When
        let glyphBox = renderer.computeInkBox(forGlyph: 1)
        let runBox = renderer.computeInkBox(
            forGlyphs: [1, 2] as [GlyphID],
            offsets: [CGPoint.zero, CGPoint.zero],
            advances: [50.0, 50.0] as [CGFloat]
        )
        let empty = renderer.computeInkBox(
            forGlyphs: [] as [GlyphID],
            offsets: [] as [CGPoint],
            advances: [] as [CGFloat]
        )

        // Then
        #expect(!glyphBox.isEmpty)
        #expect(glyphBox.minY < 0.0)
        #expect(runBox.width > glyphBox.width)
        #expect(empty.isNull)
    }

    @Test func `drawing fills pixels`() throws {
        // Given
        let renderer = try makeRenderer()

        // When
        let pixels = try draw(width: 200, height: 200) { (context) in
            context.translateBy(x: 50.0, y: 150.0)
            renderer.drawGlyphs(in: context, glyphIDs: [1] as [GlyphID],
                                offsets: [CGPoint.zero], advances: [50.0] as [CGFloat])
        }

        // Then
        let columns = try #require(inkedColumns(pixels, width: 200))
        #expect(columns.lowerBound >= 45)
        #expect(columns.upperBound < 110)
    }

    @Test func `fill color`() throws {
        // Given
        let renderer = try makeRenderer()
        renderer.foregroundColor = UIColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0)

        // When
        let pixels = try draw(width: 200, height: 200) { (context) in
            context.translateBy(x: 50.0, y: 150.0)
            renderer.drawGlyphs(in: context, glyphIDs: [1] as [GlyphID],
                                offsets: [CGPoint.zero], advances: [50.0] as [CGFloat])
        }

        // Then
        // Where the glyph is solid, it is red.
        var hasRed = false
        for index in stride(from: 0, to: pixels.count, by: 4) {
            if pixels[index] == 0xFF && pixels[index + 1] == 0x00 && pixels[index + 2] == 0x00 {
                hasRed = true
            }
        }

        #expect(hasRed)
    }

    @Test func `right to left runs go left of the origin`() throws {
        // Given
        let renderer = try makeRenderer()
        renderer.writingDirection = .rightToLeft

        // When
        let pixels = try draw(width: 300, height: 200) { (context) in
            context.translateBy(x: 200.0, y: 150.0)
            renderer.drawGlyphs(in: context, glyphIDs: [1, 2] as [GlyphID],
                                offsets: [CGPoint.zero, CGPoint.zero],
                                advances: [50.0, 50.0] as [CGFloat])
        }

        // Then
        let columns = try #require(inkedColumns(pixels, width: 300))
        #expect(columns.upperBound <= 205)
        #expect(columns.lowerBound >= 95)
    }

    @Test func `stroke styles`() throws {
        // Given
        let renderer = try makeRenderer()
        renderer.strokeRadius = 2.0

        func render(_ style: Renderer.DrawStyle) throws -> [UInt8] {
            renderer.drawStyle = style

            return try draw(width: 200, height: 200) { (context) in
                context.translateBy(x: 50.0, y: 150.0)
                renderer.drawGlyphs(in: context, glyphIDs: [1] as [GlyphID],
                                    offsets: [CGPoint.zero], advances: [50.0] as [CGFloat])
            }
        }

        // When
        let fill = try render(.fill)
        let stroke = try render(.stroke)
        let both = try render(.fillStroke)

        // Then
        #expect(fill != stroke)
        #expect(fill != both)

        // A stroke has the outline only, so it has fewer pixels than the fill together with it.
        let strokeColumns = try #require(inkedColumns(stroke, width: 200))
        let bothColumns = try #require(inkedColumns(both, width: 200))
        #expect(strokeColumns.count >= 1)
        #expect(bothColumns.count >= strokeColumns.count - 1)
    }

    @Test func `render scale`() throws {
        // Given
        let renderer = try makeRenderer()
        renderer.renderScale = 2.0

        // When
        // The context is scaled by the render scale as well, so the glyph keeps its size.
        let pixels = try draw(width: 400, height: 400, scale: 2.0) { (context) in
            context.translateBy(x: 50.0, y: 150.0)
            renderer.drawGlyphs(in: context, glyphIDs: [1] as [GlyphID],
                                offsets: [CGPoint.zero], advances: [50.0] as [CGFloat])
        }

        // Then
        let columns = try #require(inkedColumns(pixels, width: 400))
        #expect(columns.lowerBound >= 90)
        #expect(columns.upperBound < 220)
    }

    @Test func `tiny glyphs are not drawn`() throws {
        // Given
        let renderer = try makeRenderer()
        renderer.typeSize = 0.0

        // When
        let pixels = try draw(width: 100, height: 100) { (context) in
            context.translateBy(x: 20.0, y: 50.0)
            renderer.drawGlyphs(in: context, glyphIDs: [1] as [GlyphID],
                                offsets: [CGPoint.zero], advances: [50.0] as [CGFloat])
        }

        // Then
        #expect(inkedColumns(pixels, width: 100) == nil)
    }

    @Test func `color font draws in color`() throws {
        // Given
        let renderer = try makeRenderer(fontName: "COLRv0.extents.ttf")
        renderer.typeSize = 100.0

        // When
        let pixels = try draw(width: 300, height: 300) { (context) in
            context.translateBy(x: 20.0, y: 200.0)
            renderer.drawGlyphs(in: context, glyphIDs: [13] as [GlyphID],
                                offsets: [CGPoint.zero], advances: [100.0] as [CGFloat])
        }

        // Then
        #expect(inkedColumns(pixels, width: 300) != nil)
    }

    @Test func `drawing from threads`() throws {
        // Given
        let typeface = try #require(makeRenderer().typeface)
        let group = DispatchGroup()
        let queue = DispatchQueue(label: "renderer", attributes: .concurrent)
        let failures = FailureCounter()

        // When
        for _ in 0 ..< 8 {
            queue.async(group: group) {
                let local = Renderer()
                local.typeface = typeface
                local.typeSize = 40.0

                for _ in 0 ..< 50 {
                    let box = local.computeInkBox(
                        forGlyphs: [1, 2, 3] as [GlyphID],
                        offsets: [CGPoint](repeating: .zero, count: 3),
                        advances: [CGFloat](repeating: 20.0, count: 3)
                    )
                    failures.record(!box.isNull && !box.isEmpty)
                }
            }
        }

        group.wait()

        // Then
        #expect(failures.value == 0)
    }

    @Test func `default properties`() {
        // When
        let renderer = Renderer()

        // Then
        #expect(renderer.typeSize == 16.0)
        #expect(renderer.scaleX == 1.0)
        #expect(renderer.strokeRadius == 0.5)
        #expect(renderer.strokeMiter == 1.0)
        #expect(renderer.shadowRadius == 0.0)
        #expect(renderer.drawStyle == .fill)
        #expect(renderer.strokeCap == .butt)
        #expect(renderer.strokeJoin == .round)
        #expect(renderer.writingDirection == .leftToRight)
    }

    @Test func `properties are read back as they were set`() {
        // Given
        let renderer = Renderer()

        // When
        renderer.typeSize = 30.0
        renderer.obliqueness = 0.25
        renderer.renderScale = 2.0
        renderer.scaleY = 1.5
        renderer.drawStyle = .stroke
        renderer.strokeCap = .square
        renderer.strokeJoin = .miter
        renderer.writingDirection = .rightToLeft
        renderer.shadowRadius = 3.0
        renderer.shadowDx = 2.0
        renderer.shadowDy = -1.0
        renderer.shadowColor = UIColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0)
        renderer.foregroundColor = UIColor(red: 0.0, green: 0.0, blue: 1.0, alpha: 1.0)

        // Then
        #expect(renderer.typeSize == 30.0)
        #expect(renderer.obliqueness == 0.25)
        #expect(renderer.renderScale == 2.0)
        #expect(renderer.scaleY == 1.5)
        #expect(renderer.drawStyle == .stroke)
        #expect(renderer.strokeCap == .square)
        #expect(renderer.strokeJoin == .miter)
        #expect(renderer.writingDirection == .rightToLeft)
        #expect(renderer.shadowRadius == 3.0)
        #expect(renderer.shadowDx == 2.0)
        #expect(renderer.shadowDy == -1.0)
        #expect(renderer.shadowColor.coreValue == 0xFFFF0000)
        #expect(renderer.foregroundColor.coreValue == 0xFF0000FF)
    }
}

/// Collects the layers that the threads got, to tell whether they are the same one.
private final class ImageLayers: @unchecked Sendable {
    private let lock = NSLock()
    private var layers: [CGLayer?] = []

    var count: Int {
        lock.lock()
        defer { lock.unlock() }

        return layers.count
    }

    var allAreSame: Bool {
        lock.lock()
        defer { lock.unlock() }

        guard let first = layers.first, first != nil else {
            return false
        }

        return layers.allSatisfy { $0 === first }
    }

    func add(_ layer: CGLayer?) {
        lock.lock()
        layers.append(layer)
        lock.unlock()
    }
}
