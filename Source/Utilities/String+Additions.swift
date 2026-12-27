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

extension String {
    static let indexOutOfRange = "Index is out of range"

    /// Returns the slice of this string in the specified UTF-16 range. A boundary within a
    /// surrogate pair moves to the start of the code point, and one after the end to the end.
    func substring(forUTF16Range range: Range<Int>) -> Substring {
        let view = utf16
        let lowerBound = view.index(startIndex, offsetBy: range.lowerBound, limitedBy: endIndex)
            ?? endIndex
        let upperBound = view.index(lowerBound, offsetBy: range.count, limitedBy: endIndex)
            ?? endIndex

        return self[lowerBound ..< upperBound]
    }
}
