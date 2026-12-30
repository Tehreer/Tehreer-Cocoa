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

/// Specifies the base direction of a paragraph.
public enum BaseDirection: UInt8, Sendable {
    /// Base direction is left-to-right.
    case leftToRight = 0
    /// Base direction is right-to-left.
    case rightToLeft = 1
    /// Base direction depends on the first strong directional character of the paragraph according
    /// to Unicode Bidirectional Algorithm. If no strong directional character is present, the base
    /// direction is left-to-right.
    case defaultLeftToRight = 0xFE
    /// Base direction depends on the first strong directional character of the paragraph according
    /// to Unicode Bidirectional Algorithm. If no strong directional character is present, the base
    /// direction is right-to-left.
    case defaultRightToLeft = 0xFD
}

extension BaseDirection {
    var level: UInt8 {
        return self.rawValue
    }
}

/// This class implements Unicode Bidirectional Algorithm available at
/// [http://www.unicode.org/reports/tr9](http://www.unicode.org/reports/tr9).
///
/// A `BidiAlgorithm` object provides information related to individual paragraphs in source string
/// by applying rule P1. It can be used to create paragraph objects by explicitly specifying the
/// paragraph level or deriving it from rules P2 and P3. Once a paragraph object is created,
/// embedding levels of characters can be queried from it.
public final class BidiAlgorithm {
    /// Maximum explicit embedding level.
    public static let maxLevel: UInt8 = 125

    private let buffer: BidiBuffer
    private let sbAlgorithm: SBAlgorithmRef

    /// Creates a bidi algorithm object for the specified string.
    ///
    /// - Parameter string: The string to apply unicode bidirectional algorithm on.
    public init?(string: String) {
        guard !string.isEmpty else {
            return nil
        }

        buffer = BidiBuffer(string)

        var codepointSequence = SBCodepointSequence(
            stringEncoding: SBStringEncoding(SBStringEncodingUTF16),
            stringBuffer: UnsafeMutableRawPointer(mutating: buffer.data),
            stringLength: SBUInteger(buffer.length))

        sbAlgorithm = SBAlgorithmCreate(&codepointSequence)
    }

    deinit {
        SBAlgorithmRelease(sbAlgorithm)
    }

    /// The string that this object was created with.
    public var string: String {
        return buffer.string
    }

    /// The bidirectional classes of the code units of the string, one for each UTF-16 code unit.
    public var bidiClasses: BidiClasses {
        return BidiClasses(self)
    }

    /// Returns the boundary of the first paragraph within the specified UTF-16 range.
    ///
    /// The boundary of the paragraph occurs after a character whose bidirectional type is Paragraph
    /// Separator (B), or the `codeUnitRange.upperLimit` if no such character exists before it. The
    /// exception to this rule is when a Carriage Return (CR) is followed by a Line Feed (LF). Both
    /// CR and LF are paragraph separators, but in that case, the boundary of the paragraph is
    /// considered after LF character.
    ///
    /// - Parameter codeUnitRange: The suggested UTF-16 range of the paragraph in source string.
    /// - Returns: The boundary of the first paragraph within the specified code unit range.
    public func paragraphBoundary(inCodeUnitRange codeUnitRange: Range<Int>) -> Int {
        let paragraphOffset = SBUInteger(codeUnitRange.lowerBound)
        let suggestedLength = SBUInteger(codeUnitRange.count)
        var actualLength: SBUInteger = 0

        SBAlgorithmGetParagraphBoundary(sbAlgorithm,
                                        paragraphOffset, suggestedLength,
                                        &actualLength, nil)

        return Int(paragraphOffset + actualLength)
    }

    /// Creates a paragraph object processed with Unicode Bidirectional Algorithm.
    ///
    /// This method processes only first paragraph starting at `codeUnitRange.lowerBound` and ending
    /// at either `codeUnitRange.upperBound` or some character before it, in accordance with Rule P1
    /// of Unicode Bidirectional Algorithm.
    ///
    /// The paragraph level is determined by applying Rules P2-P3 and embedding levels are resolved
    /// by applying Rules X1-I2.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The suggested UTF-16 range of the paragraph in source string.
    ///   - direction: The base direction of the paragraph.
    /// - Returns: A paragraph object processed with Unicode Bidirectional Algorithm.
    public func makeParagraph(codeUnitRange: Range<Int>, direction: BaseDirection) -> BidiParagraph? {
        return makeParagraph(codeUnitRange: codeUnitRange, baseLevel: direction.level)
    }

    /// Creates a paragraph object processed with Unicode Bidirectional Algorithm.
    ///
    /// This method processes only first paragraph starting at `codeUnitRange.lowerBound` and ending
    /// at either `codeUnitRange.upperBound` or some character before it, in accordance with Rule P1
    /// of Unicode Bidirectional Algorithm.
    ///
    /// The paragraph level is overridden by `baseLevel` parameter and embedding levels are resolved
    /// by applying Rules X1-I2.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The suggested UTF-16 range of the paragraph in source string.
    ///   - baseLevel: Base level to override.
    /// - Returns: A paragraph object processed with Unicode Bidirectional Algorithm.
    public func makeParagraph(codeUnitRange: Range<Int>, baseLevel: UInt8) -> BidiParagraph? {
        let bufferRange = Range(uncheckedBounds: (0, buffer.length))
        let clampedRange = codeUnitRange.clamped(to: bufferRange)
        if clampedRange.isEmpty {
            return nil
        }

        let paragraphOffset = SBUInteger(codeUnitRange.lowerBound)
        let suggestedLength = SBUInteger(codeUnitRange.count)
        let inputLevel = SBLevel(baseLevel)
        let sbParagraph = SBAlgorithmCreateParagraph(
            sbAlgorithm,
            paragraphOffset,
            suggestedLength,
            inputLevel
        )

        return BidiParagraph(buffer: buffer, sbParagraph: sbParagraph!)
    }
}

// MARK: - BidiClasses

extension BidiAlgorithm {
    /// A collection of the bidirectional classes of the code units of a string, whose indices are
    /// those of the UTF-16 code units.
    public struct BidiClasses: RandomAccessCollection {
        private let owner: BidiAlgorithm

        init(_ owner: BidiAlgorithm) {
            self.owner = owner
        }

        /// The index to the first element.
        public var startIndex: Int {
            return 0
        }

        /// The index after the last element.
        public var endIndex: Int {
            return owner.buffer.length
        }

        /// Accesses the bidirectional class at the specified position.
        ///
        /// - Parameter index: The position of the element to access.
        public subscript(index: Int) -> BidiClass {
            precondition(index >= 0 && index < count, .indexOutOfRange)

            let types = SBAlgorithmGetBidiTypesPtr(owner.sbAlgorithm)!
            return BidiClass(rawValue: Int(types[index])) ?? .unknown
        }
    }
}
