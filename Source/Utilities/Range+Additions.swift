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

import Foundation

extension Range where Bound == Int {
    /// Creates the range of the UTF-16 code units that the specified range of a string covers, which
    /// is what a parameter such as `codeUnitRange` takes.
    ///
    /// ```swift
    /// let word = string.range(of: "word")!
    /// let line = typesetter.makeSimpleLine(codeUnitRange: Range(codeUnitsOf: word, in: string))
    /// ```
    ///
    /// - Parameters:
    ///   - range: A range of valid indices of the string.
    ///   - string: The string that the indices are of.
    public init(codeUnitsOf range: Range<String.Index>, in string: String) {
        let view = string.utf16
        let lowerBound = view.distance(from: view.startIndex, to: range.lowerBound)
        let count = view.distance(from: range.lowerBound, to: range.upperBound)

        self = lowerBound ..< lowerBound + count
    }
}
