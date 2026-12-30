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

/// Represents the setting of an OpenType feature, such as `liga` with a value of zero to turn
/// ligatures off, or `smcp` with a value of one to turn small capitals on.
public struct FontFeature: Hashable, Sendable {
    /// The tag of the feature that identifies its typographic function and effects.
    public let tag: SFNTTag

    /// The value of the feature. Zero turns the feature off and one turns it on, while a value of
    /// two or more picks an alternate of the features that have some. A negative value is taken as
    /// zero.
    public let value: Int

    /// Creates the setting of a feature.
    ///
    /// - Parameters:
    ///   - tag: The tag of the feature.
    ///   - value: The value of the feature.
    public init(tag: SFNTTag, value: Int) {
        self.tag = tag
        self.value = value
    }
}
