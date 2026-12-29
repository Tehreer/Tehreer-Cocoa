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

internal import SheenBidi

import Foundation

/// A `BidiParagraph` represents a single paragraph of text processed with rules X1-I2 of Unicode
/// Bidirectional Algorithm. It contains the resolved embedding levels of all the characters of a
/// paragraph and provides the facility to query them or iterate over their runs.
public struct BidiParagraph: Sendable {
    final class Storage: @unchecked Sendable {
        let buffer: BidiBuffer
        let sbParagraph: SBParagraphRef

        /// Takes over the reference of the paragraph of SheenBidi.
        init(buffer: BidiBuffer, sbParagraph: SBParagraphRef) {
            self.buffer = buffer
            self.sbParagraph = sbParagraph
        }

        deinit {
            SBParagraphRelease(sbParagraph)
        }
    }

    private let storage: Storage

    init(buffer: BidiBuffer, sbParagraph: SBParagraphRef) {
        self.storage = Storage(buffer: buffer, sbParagraph: sbParagraph)
    }

    var buffer: BidiBuffer {
        return storage.buffer
    }

    var sbParagraph: SBParagraphRef {
        return storage.sbParagraph
    }

    /// The UTF-16 range of this paragraph in source string.
    public var codeUnitRange: Range<Int> {
        let offset = Int(SBParagraphGetOffset(sbParagraph))
        let length = Int(SBParagraphGetLength(sbParagraph))

        return Range(uncheckedBounds: (offset, offset + length))
    }

    /// The text of this paragraph, as a slice of the source string whose indices are valid in it.
    ///
    /// If `codeUnitRange` splits a surrogate pair, the boundary of the slice moves to the start of
    /// the code point, so lengths and positions are to be taken from `codeUnitRange`. A slice keeps
    /// the whole source string in memory; make a `String` of it to store it for long.
    public var substring: Substring {
        return buffer.string.substring(forUTF16Range: codeUnitRange)
    }

    /// The base level of this paragraph.
    public var baseLevel: UInt8 {
        return UInt8(SBParagraphGetBaseLevel(sbParagraph))
    }

    /// The collection containing the levels of all characters in this paragraph.
    public var embeddingLevels: EmbeddingLevels {
        return EmbeddingLevels(self)
    }

    /// The sequence of logically ordered runs in this paragraph.
    public var logicalRuns: RunSequence {
        return RunSequence(self)
    }

    /// Creates a line object of specified range by applying Rules L1-L2 of Unicode Bidirectional
    /// Algorithm.
    ///
    /// - Parameter codeUnitRange: The UTF-16 range of the line in source string.
    /// - Returns: A line object processed with Rules L1-L2 of Unicode Bidirectional Algorithm.
    public func makeLine(codeUnitRange: Range<Int>) -> BidiLine? {
        let clampedRange = codeUnitRange.clamped(to: self.codeUnitRange)
        if clampedRange.isEmpty {
            return nil
        }

        let lineOffset = SBUInteger(clampedRange.lowerBound)
        let lineLength = SBUInteger(clampedRange.count)
        let sbLine = SBParagraphCreateLine(sbParagraph, lineOffset, lineLength)

        return BidiLine(buffer: buffer, sbLine: sbLine!)
    }
}

// MARK: - Equatable

extension BidiParagraph: Equatable {
    /// Two paragraphs are equal if they have the same text and range, the same base level and the
    /// same embedding levels. The text around them does not count.
    public static func == (lhs: BidiParagraph, rhs: BidiParagraph) -> Bool {
        if lhs.storage === rhs.storage {
            return true
        }

        return lhs.codeUnitRange == rhs.codeUnitRange
            && lhs.baseLevel == rhs.baseLevel
            && lhs.embeddingLevels.elementsEqual(rhs.embeddingLevels)
            && lhs.substring == rhs.substring
    }
}

// MARK: - EmbeddingLevels

extension BidiParagraph {
    /// A collection of the embedding levels of a paragraph, represented by UTF-16 code unit indices.
    public struct EmbeddingLevels: RandomAccessCollection {
        private let owner: BidiParagraph
        private let pointer: UnsafePointer<SBLevel>!

        init(_ owner: BidiParagraph) {
            self.owner = owner
            self.pointer = SBParagraphGetLevelsPtr(owner.sbParagraph)
            self.count = Int(SBParagraphGetLength(owner.sbParagraph))
        }

        /// The number of elements in the collection.
        public let count: Int

        /// The index to the first element.
        public var startIndex: Int {
            return 0
        }

        /// The index after the last element.
        public var endIndex: Int {
            return count
        }

        /// Accesses the embedding level at the specified position.
        ///
        /// - Parameter index: The position of the element to access. `index` must be greater than
        ///                    or equal to `startIndex` and less than `endIndex`.
        public subscript(index: Int) -> UInt8 {
            precondition(index >= 0 && index < count, String.indexOutOfRange)

            return pointer[index]
        }
    }
}

// MARK: - RunSequence

extension BidiParagraph {
    /// A sequence of bidirectional runs in a paragraph.
    public struct RunSequence: Sequence {
        private let owner: BidiParagraph

        init(_ owner: BidiParagraph) {
            self.owner = owner
        }

        /// Returns an iterator over the elements of this sequence.
        public func makeIterator() -> RunIterator {
            return RunIterator(owner)
        }
    }

    /// An iterator over the bidirectional runs.
    public struct RunIterator: IteratorProtocol {
        private let owner: BidiParagraph
        private var levelIndex: Int

        init(_ owner: BidiParagraph) {
            self.owner = owner
            self.levelIndex = 0
        }

        /// Advances to the next bidirectional run and returns it, or `nil` if no next run exists.
        public mutating func next() -> BidiRun? {
            let sbParagraph = owner.sbParagraph
            let paragraphOffset = SBParagraphGetOffset(sbParagraph)
            let paragraphLength = SBParagraphGetLength(sbParagraph)

            if levelIndex < paragraphLength {
                let levelsPtr = SBParagraphGetLevelsPtr(sbParagraph)!
                let currentLevel = levelsPtr[levelIndex]
                var nextIndex = levelIndex + 1

                while nextIndex < paragraphLength {
                    if levelsPtr[nextIndex] != currentLevel {
                        break
                    }

                    nextIndex += 1
                }

                let runOffset = Int(paragraphOffset) + levelIndex
                let runLength = nextIndex - levelIndex
                let runRange = Range(uncheckedBounds: (runOffset, runOffset + runLength))

                levelIndex = nextIndex

                return BidiRun(string: owner.buffer.string,
                               codeUnitRange: runRange,
                               embeddingLevel: currentLevel)
            }

            return nil
        }
    }
}
