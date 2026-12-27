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

/// A script run represents a sequence of characters which have the same script.
///
/// Two runs are equal if they have the same text, range and script.
public struct ScriptRun: Hashable, Sendable {
    /// The UTF-16 range of the run in source string.
    public let codeUnitRange: Range<Int>

    /// The resolved script of the run.
    public let script: Script

    /// The text of this run, as a slice of the source string whose indices are valid in it.
    ///
    /// If `codeUnitRange` splits a surrogate pair, the boundary of the slice moves to the start of
    /// the code point, so lengths and positions are to be taken from `codeUnitRange`. A slice keeps
    /// the whole source string in memory; make a `String` of it to store it for long.
    public let substring: Substring

    init(string: String, codeUnitRange: Range<Int>, script: Script) {
        self.codeUnitRange = codeUnitRange
        self.script = script
        self.substring = string.substring(forUTF16Range: codeUnitRange)
    }
}
