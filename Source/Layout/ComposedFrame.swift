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

/// What a `ComposedFrame` and its copies share: the frame of Core, which never changes, what the
/// frame needs to find the objects of the text that made it, and the lines that are made for it the
/// first time they are asked for.
// Unchecked because the frame of Core is immutable, the rest is set once in the initializer, and
// the line cache is locked.
final class ComposedFrameStorage: @unchecked Sendable {
    let core: TRComposedFrameRef
    let string: String
    let objects: CoreTextObjects
    let lineCache = Lazy<[ComposedLine]>()

    /// Takes over the reference of the frame of Core.
    init(core: TRComposedFrameRef, string: String, objects: CoreTextObjects) {
        self.core = core
        self.string = string
        self.objects = objects
    }

    deinit {
        TRComposedFrameRelease(core)
    }
}

/// Represents a frame containing multiple lines of text. It is the output resulting from
/// text-framing process performed by a typesetter.
public struct ComposedFrame: Sendable {
    private let storage: ComposedFrameStorage

    init(core: TRComposedFrameRef, string: String, objects: CoreTextObjects) {
        self.storage = ComposedFrameStorage(core: core, string: string, objects: objects)
    }

    var core: TRComposedFrameRef {
        return storage.core
    }

    var string: String {
        return storage.string
    }

    private var objects: CoreTextObjects {
        return storage.objects
    }

    /// The UTF-16 range of this frame in source string.
    public var codeUnitRange: Range<Int> {
        return Int(TRComposedFrameGetStartIndex(core)) ..< Int(TRComposedFrameGetEndIndex(core))
    }

    /// The index to the first character of this frame in source string.
    public var startIndex: String.Index {
        return string.characterIndex(forUTF16Index: codeUnitRange.lowerBound)
    }

    /// The index after the last character of this frame in source string.
    public var endIndex: String.Index {
        return string.characterIndex(forUTF16Index: codeUnitRange.upperBound)
    }

    /// The width of this frame.
    public var width: CGFloat {
        return CGFloat(TRComposedFrameGetWidth(core))
    }

    /// The height of this frame.
    public var height: CGFloat {
        return CGFloat(TRComposedFrameGetHeight(core))
    }

    /// The lines of this frame.
    public var lines: Lines {
        return Lines(storage.lineCache.get {
            (0 ..< TRComposedFrameGetLineCount(core)).map {
                ComposedLine(
                    core: TRComposedLineRetain(TRComposedFrameGetLine(core, $0)!),
                    string: string,
                    objects: objects
                )
            }
        })
    }

    /// Returns the index of line containing the specified UTF-16 code unit index.
    ///
    /// - Parameter index: The index of UTF-16 code unit for which to return the line index.
    /// - Returns: The index of line containing the specified UTF-16 code unit index.
    public func indexOfLine(forCodeUnitAt index: Int) -> Int {
        precondition(index >= codeUnitRange.lowerBound && index <= codeUnitRange.upperBound, .indexOutOfRange)

        let lineIndex = TRComposedFrameGetLineIndexForCodeUnit(core, TRUInteger(index))

        return lineIndex == TRUInteger.max ? -1 : Int(lineIndex)
    }

    /// Returns the index of line containing the specified character index.
    ///
    /// - Parameter index: The index of character for which to return the line index.
    /// - Returns: The index of line containing the specified character index.
    public func indexOfLine(forCharacterAt index: String.Index) -> Int {
        precondition(index >= startIndex && index <= endIndex, .indexOutOfRange)

        return indexOfLine(forCodeUnitAt: string.utf16Index(forCharacterAt: index))
    }

    /// Returns the index of a suitable line representing the specified position.
    ///
    /// - Parameter position: The position for which to return the line index.
    /// - Returns: The index of a suitable line representing the specified position.
    public func indexOfLine(at position: CGPoint) -> Int {
        guard !lines.isEmpty else {
            return -1
        }

        return Int(
            TRComposedFrameGetLineIndexAtPosition(
                core, TRPoint(x: TRFloat(position.x), y: TRFloat(position.y))
            )
        )
    }

    /// Returns the index of the first UTF-16 code unit of the cluster that is under the specified
    /// position, which is the character that a point hits. The line is the one whose top and
    /// bottom have the y of the position, and the x is measured from the origin of that line. A
    /// cluster is never split.
    ///
    /// - Parameter position: The position in the coordinates of this frame.
    /// - Returns: The index of the first UTF-16 code unit of the cluster in source string, or
    ///            `nil` if no character is there: the position is above or below the lines,
    ///            outside the runs of the line, or the frame has no lines.
    public func clusterStart(forCodeUnitAt position: CGPoint) -> Int? {
        let index = TRComposedFrameGetClusterStartAtPosition(
            core,
            TRPoint(x: TRFloat(position.x), y: TRFloat(position.y))
        )

        return index == TRUInteger.max ? nil : Int(index)
    }

    /// Returns the index of the first character of the cluster that is under the specified
    /// position.
    ///
    /// - Parameter position: The position in the coordinates of this frame.
    /// - Returns: The index of the first character of the cluster in source string, or `nil` if
    ///            no character is there (see `clusterStart(forCodeUnitAt:)`).
    public func clusterStart(forCharacterAt position: CGPoint) -> String.Index? {
        guard let index = clusterStart(forCodeUnitAt: position) else {
            return nil
        }

        return string.characterIndex(forUTF16Index: index)
    }

    /// Creates a path that contains a set of rectangles covering the specified UTF-16 code unit range.
    ///
    /// - Parameter codeUnitRange: The selection range in source string.
    /// - Returns: A path that contains a set of rectangles covering the specified UTF-16 range.
    public func selectionPath(forCodeUnitRange codeUnitRange: Range<Int>) -> CGPath {
        let selectionPath = CGMutablePath()

        guard !codeUnitRange.isEmpty else {
            return selectionPath
        }

        let user = Unmanaged.passUnretained(selectionPath).toOpaque()

        _ = TRComposedFrameEnumerateSelection(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            { (user, rect, _) in
                let path = Unmanaged<CGMutablePath>.fromOpaque(user!).takeUnretainedValue()
                path.addRect(CGRect(rect))
            },
            user
        )

        return selectionPath
    }

    /// Creates a path that contains a set of rectangles covering the specified character range.
    ///
    /// - Parameter characterRange: The selection range in source string.
    /// - Returns: A path that contains a set of rectangles covering the specified character range.
    public func selectionPath(forCharacterRange characterRange: Range<String.Index>) -> CGPath {
        return selectionPath(forCodeUnitRange: string.utf16Range(forCharacterRange: characterRange))
    }

    /// Draws this frame in the `context` with the specified renderer, line by line in the order of
    /// the text, as `ComposedLine.draw(with:in:)` does. Selections and carets are not drawn.
    ///
    /// - Parameters:
    ///   - renderer: The renderer with which to draw the frame.
    ///   - context: The context in which to draw the frame.
    ///   - point: The position at which to draw the frame.
    public func draw(with renderer: Renderer, in context: CGContext, at point: CGPoint) {
        renderer.withDrawing(in: context, objects: objects) {
            TRComposedFrameDraw(
                core,
                renderer.core,
                TRPoint(x: TRFloat(point.x), y: TRFloat(point.y))
            )
        }
    }
}

// MARK: - Equatable

extension ComposedFrame: Equatable {
    /// Two frames are equal if they were made from the same text and have the same size and the
    /// same lines. They need not be the same frame: two frames that are resolved separately from
    /// the same input are equal.
    public static func == (lhs: ComposedFrame, rhs: ComposedFrame) -> Bool {
        if lhs.storage === rhs.storage {
            return true
        }

        guard lhs.codeUnitRange == rhs.codeUnitRange,
              lhs.width == rhs.width,
              lhs.height == rhs.height,
              lhs.string == rhs.string else {
            return false
        }

        return lhs.lines.elementsEqual(rhs.lines)
    }
}

// MARK: - Collections

extension ComposedFrame {
    /// A collection of the lines of a composed frame.
    public struct Lines: RandomAccessCollection {
        private let elements: [ComposedLine]

        init(_ elements: [ComposedLine]) {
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
        public subscript(index: Int) -> ComposedLine {
            precondition(index >= 0 && index < elements.count, String.indexOutOfRange)

            return elements[index]
        }
    }
}
