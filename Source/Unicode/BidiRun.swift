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

/// A bidi run represents a sequence of characters which have the same embedding level. The
/// direction of run is considered right-to-left, if its embedding level is odd.
///
/// Two runs are equal if they have the same text, range and embedding level.
public struct BidiRun: Hashable, Sendable {
    /// The UTF-16 range of the run in source string.
    public let codeUnitRange: Range<Int>

    /// The embedding level of the run.
    public let embeddingLevel: UInt8

    /// The text of this run, as a slice of the source string whose indices are valid in it.
    ///
    /// If `codeUnitRange` splits a surrogate pair, the boundary of the slice moves to the start of
    /// the code point, so lengths and positions are to be taken from `codeUnitRange`. A slice keeps
    /// the whole source string in memory; make a `String` of it to store it for long.
    public let substring: Substring

    init(string: String, codeUnitRange: Range<Int>, embeddingLevel: UInt8) {
        self.codeUnitRange = codeUnitRange
        self.embeddingLevel = embeddingLevel
        self.substring = string.substring(forUTF16Range: codeUnitRange)
    }
}

extension BidiRun {
    /// A Boolean value that indicates whether the run is right-to-left.
    public var isRightToLeft: Bool {
        return (embeddingLevel & 1) == 1
    }
}

/// Represents a pair of a unicode code point at a specific index in source string.
public struct BidiPair: Hashable, Sendable {
    /// The index of actual UTF-16 code unit.
    public let codeUnitIndex: Int

    /// The code point of actual character in source string.
    public let actualCodePoint: UnicodeScalar

    /// The code point of character forming a pair with actual character.
    public let pairingCodePoint: UnicodeScalar

    init(codeUnitIndex: Int, actualCodePoint: UnicodeScalar, pairingCodePoint: UnicodeScalar) {
        self.codeUnitIndex = codeUnitIndex
        self.actualCodePoint = actualCodePoint
        self.pairingCodePoint = pairingCodePoint
    }
}
