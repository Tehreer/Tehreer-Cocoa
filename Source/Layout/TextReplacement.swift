//
// Copyright (C) 2023-2026 Muhammad Tayyab Akram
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
import CoreGraphics

/// Content that is shown in place of a part of a text, taking the room that it tells.
///
/// The room is asked for on whichever thread lays out the text, so a replacement must be safe to use
/// from any thread. A conforming class is usually `final` with properties that do not change. One
/// that guards its own state can be declared `@unchecked Sendable` instead.
public protocol TextReplacement: AnyObject, Sendable {
    var ascent: CGFloat { get }
    var descent: CGFloat { get }
    var leading: CGFloat { get }

    var width: CGFloat { get }

    func draw(in context: CGContext)
}
