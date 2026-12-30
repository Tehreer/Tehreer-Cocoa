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
import SwiftUI

/// A range of code units that `StyledText` and `ScrollableText` cover with a color behind the text,
/// such as a selected verse or a pressed link. Highlights only repaint, the text is not laid out
/// again, so they can follow a finger.
@available(iOS 15.0, *)
public struct TextHighlight: Equatable, Sendable {
    /// The range of UTF-16 code units to cover.
    public var codeUnitRange: Range<Int>

    /// The color of this highlight, or `nil` to use the `highlightColor` of the text.
    public var color: Color?

    /// Creates a highlight.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The range of UTF-16 code units to cover.
    ///   - color: The color of the highlight, or `nil` to use the `highlightColor` of the text.
    public init(codeUnitRange: Range<Int>, color: Color? = nil) {
        precondition(codeUnitRange.lowerBound >= 0, "Bad range: \(codeUnitRange)")

        self.codeUnitRange = codeUnitRange
        self.color = color
    }
}
