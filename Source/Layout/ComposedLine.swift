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


internal import Tehreer

import CoreGraphics
import Foundation

/// Represents a line of text consisting of an array of `GlyphRun` values in visual order.
public struct ComposedLine: Sendable {
    final class Storage: @unchecked Sendable {
        let trComposedLine: TRComposedLineRef
        let string: String
        let objects: CoreTextObjects
        let runCache = Lazy<[GlyphRun]>()

        /// Takes over the reference of the line of Core.
        init(trComposedLine: TRComposedLineRef, string: String, objects: CoreTextObjects) {
            self.trComposedLine = trComposedLine
            self.string = string
            self.objects = objects
        }

        deinit {
            TRComposedLineRelease(trComposedLine)
        }
    }

    private let storage: Storage

    init(trComposedLine: TRComposedLineRef, string: String, objects: CoreTextObjects) {
        self.storage = Storage(trComposedLine: trComposedLine, string: string, objects: objects)
    }

    var trComposedLine: TRComposedLineRef {
        return storage.trComposedLine
    }

    private var string: String {
        return storage.string
    }

    private var objects: CoreTextObjects {
        return storage.objects
    }

    /// The UTF-16 range of this line in source string.
    public var codeUnitRange: Range<Int> {
        return Int(TRComposedLineGetStartIndex(trComposedLine))
            ..< Int(TRComposedLineGetEndIndex(trComposedLine))
    }

    /// The text of this line, as a slice of the source string whose indices are valid in it.
    ///
    /// If `codeUnitRange` splits a surrogate pair, the boundary of the slice moves to the start of
    /// the code point, so lengths and positions are to be taken from `codeUnitRange`. A slice keeps
    /// the whole source string in memory; make a `String` of it to store it for long.
    public var substring: Substring {
        return string.substring(forUTF16Range: codeUnitRange)
    }

    /// The paragraph level of this line.
    public var paragraphLevel: UInt8 {
        return TRComposedLineGetParagraphLevel(trComposedLine)
    }

    /// The origin of this line in parent frame.
    public var origin: CGPoint {
        return CGPoint(TRComposedLineGetOrigin(trComposedLine))
    }

    /// The ascent of this line which is the maximum ascent from the baseline of all runs.
    public var ascent: CGFloat {
        return CGFloat(TRComposedLineGetAscent(trComposedLine))
    }

    /// The descent of this line which is the maximum descent from the baseline of all runs.
    public var descent: CGFloat {
        return CGFloat(TRComposedLineGetDescent(trComposedLine))
    }

    /// The leading of this line which is the maximum leading of all runs.
    public var leading: CGFloat {
        return CGFloat(TRComposedLineGetLeading(trComposedLine))
    }

    /// The typographic width of this line.
    public var width: CGFloat {
        return CGFloat(TRComposedLineGetWidth(trComposedLine))
    }

    /// The typographic height of this line.
    public var height: CGFloat {
        return CGFloat(TRComposedLineGetHeight(trComposedLine))
    }

    /// A Boolean value that indicates whether the text of this line is cut short, as by a
    /// truncation token.
    public var isTruncated: Bool {
        return TRComposedLineIsTruncated(trComposedLine) != 0
    }

    /// Whether this line is the line of a view that has a line of its own.
    var isBlock: Bool {
        return TRComposedLineIsBlock(trComposedLine) != 0
    }

    /// The typographic extent corresponding to the trailing whitespace characters in this line.
    public var trailingWhitespaceExtent: CGFloat {
        return CGFloat(TRComposedLineGetTrailingWhitespaceExtent(trComposedLine))
    }

    /// The glyph runs of this line in visual order.
    public var runs: Runs {
        return Runs(storage.runCache.get {
            (0 ..< TRComposedLineGetGlyphRunCount(trComposedLine)).map {
                GlyphRun(
                    trGlyphRun: TRComposedLineGetGlyphRun(trComposedLine, $0)!,
                    string: string,
                    objects: objects
                )
            }
        })
    }

    /// Determines the distance of the specified UTF-16 code unit from the start of the line assumed
    /// at zero.
    ///
    /// - Parameters:
    ///   - index: The index of the UTF-16 code unit in source string.
    /// - Returns: The distance of the specified UTF-16 code unit from the start of the line assumed
    ///            at zero.
    public func distance(forCodeUnitAt index: Int) -> CGFloat {
        precondition(index >= codeUnitRange.lowerBound && index <= codeUnitRange.upperBound, .indexOutOfRange)

        var distance: TRFloat = 0
        _ = TRComposedLineGetCodeUnitDistance(trComposedLine, TRUInteger(index), &distance)

        return CGFloat(distance)
    }

    /// Returns an array of visual edges corresponding to the specified range of UTF-16 code units.
    ///
    /// The resulting array will contain pairs of leading and trailing edges sorted from left to
    /// right. There will be a separate pair for each glyph run occurred in the specified code unit
    /// range. Each edge will be positioned relative to the start of the line assumed at zero.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The range of UTF-16 code units in source string.
    /// - Returns: An array of visual edges corresponding to the specified UTF-16 code unit range.
    public func visualEdges(forCodeUnitRange codeUnitRange: Range<Int>) -> [CGFloat] {
        let clampedRange = codeUnitRange.clamped(to: self.codeUnitRange)

        guard !clampedRange.isEmpty else {
            return []
        }

        var edges: [CGFloat] = []

        withUnsafeMutablePointer(to: &edges) { (pointer) in
            _ = TRComposedLineEnumerateVisualEdges(
                trComposedLine,
                TRUInteger(clampedRange.lowerBound),
                TRUInteger(clampedRange.count),
                { (user, left, right, _) in
                    let edges = user!.assumingMemoryBound(to: [CGFloat].self)
                    edges.pointee.append(CGFloat(left))
                    edges.pointee.append(CGFloat(right))
                },
                pointer
            )
        }

        return edges
    }

    /// Returns the index of UTF-16 code unit nearest to the specified distance.
    ///
    /// - Parameters:
    ///   - distance: The distance for which to determine the UTF-16 code unit index. It should be
    ///               offset from zero origin.
    /// - Returns: The index of UTF-16 code unit in source string, nearest to the specified
    ///            distance.
    public func indexOfCodeUnit(at distance: CGFloat) -> Int {
        return Int(TRComposedLineGetCodeUnitIndexAtDistance(trComposedLine, TRFloat(distance)))
    }

    /// Returns the index of the first UTF-16 code unit of the cluster that covers the specified
    /// distance. A cluster is never split, so unlike `indexOfCodeUnit(at:)`, which gives the
    /// nearest boundary, this gives the cluster that is hit, for either direction of text.
    ///
    /// - Parameter distance: The distance from the left edge of this line.
    /// - Returns: The index of the first UTF-16 code unit of the cluster in source string, or
    ///            `nil` if nothing is hit: the distance is before the left edge or at or after
    ///            the right edge of the runs, it is NaN, it is on a truncation token, or the line
    ///            has no runs.
    public func clusterStart(forCodeUnitAt distance: CGFloat) -> Int? {
        let index = TRComposedLineGetClusterStartAtDistance(trComposedLine, TRFloat(distance))

        return index == TRUInteger.max ? nil : Int(index)
    }

    /// Returns the pen offset required to draw flush text.
    ///
    /// - Parameters:
    ///   - flushFactor: Specifies the kind of flushness. A flush factor of 0 or less indicates left
    ///                  flush. A flushFactor of 1.0 or more indicates right flush. Flush factors
    ///                  between 0 and 1.0 indicate varying degrees of center flush, with a value of
    ///                  0.5 being totally center flush.
    ///   - flushExtent: Specifies the extent that the flushness operation should apply to.
    /// - Returns: A value which can be used to offset the current pen position for the flush
    ///            operation.
    public func penOffset(forFlushFactor flushFactor: CGFloat, flushExtent: CGFloat) -> CGFloat {
        return CGFloat(TRComposedLineGetPenOffset(
            trComposedLine,
            TRFloat(flushFactor),
            TRFloat(flushExtent)
        ))
    }

    /// Calculates the ink box of this line, which is the smallest rectangle that encloses what is
    /// drawn for its glyphs, relative to the origin of the line. It is a null rectangle if nothing
    /// is drawn.
    ///
    /// The renderer is set up for each run while it is measured, and gets back what it had.
    ///
    /// - Parameter renderer: The renderer with the glyph cache to use, and with the settings that
    ///                       are not the runs'.
    /// - Returns: A rectangle that tightly encloses the glyphs of this line.
    public func computeInkBox(with renderer: Renderer) -> CGRect {
        return CGRect(inkBox: TRComposedLineComputeInkBox(trComposedLine, renderer.trRenderer))
    }

    /// Draws this line in the `context` with the specified renderer. The runs are drawn one after
    /// another in their visual order: the background, the glyphs and then the decorations of a run,
    /// before those of the next one. The backgrounds are as tall as the line.
    ///
    /// - Parameters:
    ///   - renderer: The renderer with which to draw the line.
    ///   - context: The context in which to draw the line.
    public func draw(with renderer: Renderer, in context: CGContext) {
        // The origin of the line is where it is placed in its frame. Here it is drawn at the
        // current position of the context, so the origin is taken back.
        let origin = TRPoint(
            x: -TRComposedLineGetOrigin(trComposedLine).x,
            y: -TRComposedLineGetOrigin(trComposedLine).y
        )

        renderer.withDrawing(in: context, objects: objects) {
            TRComposedLineDraw(trComposedLine, renderer.trRenderer, origin)
        }
    }
}

// MARK: - Equatable

extension ComposedLine: Equatable {
    /// Two lines are equal if they have the same text and range, the same place and metrics, and
    /// the same runs. The text around them does not count.
    public static func == (lhs: ComposedLine, rhs: ComposedLine) -> Bool {
        if lhs.storage === rhs.storage {
            return true
        }

        guard lhs.codeUnitRange == rhs.codeUnitRange,
              lhs.paragraphLevel == rhs.paragraphLevel,
              lhs.origin == rhs.origin,
              lhs.width == rhs.width else {
            return false
        }

        guard lhs.ascent == rhs.ascent,
              lhs.descent == rhs.descent,
              lhs.leading == rhs.leading,
              lhs.trailingWhitespaceExtent == rhs.trailingWhitespaceExtent,
              lhs.isTruncated == rhs.isTruncated,
              lhs.isBlock == rhs.isBlock,
              lhs.substring == rhs.substring else {
            return false
        }

        return lhs.runs.elementsEqual(rhs.runs)
    }
}

// MARK: - Collections

extension ComposedLine {
    /// A collection of the glyph runs of a composed line in visual order.
    public struct Runs: RandomAccessCollection {
        private let elements: [GlyphRun]

        init(_ elements: [GlyphRun]) {
            self.elements = elements
        }

        /// The number of elements in the collection.
        public var count: Int {
            return elements.count
        }

        /// The index to the first element.
        public var startIndex: Int {
            return 0
        }

        /// The index after the last element.
        public var endIndex: Int {
            return elements.count
        }

        /// Accesses the element at the specified position.
        ///
        /// - Parameter index: The position of the element to access. `index` must be greater than
        ///                    or equal to `startIndex` and less than `endIndex`.
        public subscript(index: Int) -> GlyphRun {
            precondition(index >= 0 && index < elements.count, String.indexOutOfRange)

            return elements[index]
        }
    }
}
