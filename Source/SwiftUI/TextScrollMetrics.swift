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

import CoreGraphics
import Foundation

/// How a `ScrollableText` is scrolled, as it is reported to `onScrollChange`. All the distances are
/// in points.
@available(iOS 15.0, *)
public struct TextScrollMetrics: Equatable, Sendable {
    /// The distance of the top of the text from the top of the view.
    public var offset: CGFloat

    /// The height of the view.
    public var viewportHeight: CGFloat

    /// The height of the text with its padding.
    public var contentHeight: CGFloat

    /// The index of the first UTF-16 code unit that is visible, or `nil` until the text is laid
    /// out.
    public var firstVisibleCodeUnitIndex: Int?

    /// The farthest `offset` that the text allows, which is `0` when it fits the view.
    public var maxOffset: CGFloat {
        return max(contentHeight - viewportHeight, .zero)
    }
}
