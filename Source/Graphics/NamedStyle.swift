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

/// Represents font named style. It is a plain value that does not depend on the typeface that it
/// was read from.
public struct NamedStyle: Hashable, Sendable {
    /// The style name.
    public let styleName: String

    /// The coordinates, in the order of the variation axes.
    public let coordinates: [CGFloat]

    /// The post script name.
    public let postScriptName: String?

    /// Creates a named style.
    ///
    /// - Parameters:
    ///   - styleName: The style name.
    ///   - coordinates: The coordinates, in the order of the variation axes. There must be at least
    ///                  one.
    ///   - postScriptName: The post script name.
    public init(styleName: String, coordinates: [CGFloat], postScriptName: String?) {
        precondition(!coordinates.isEmpty, "The coordinates array is empty")

        self.styleName = styleName
        self.coordinates = coordinates
        self.postScriptName = postScriptName
    }

    init(style: TRNamedStyle) {
        self.styleName = String(style.subfamilyName)
        self.coordinates = (0 ..< Int(style.coordinateCount)).map {
            CGFloat(style.coordinatesPtr![$0])
        }
        self.postScriptName = style.postScriptName.map { String($0) }
    }
}
