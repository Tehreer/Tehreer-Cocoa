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

/// A collection whose elements are stored in the memory of Core in the layout of Core's raw type.
///
/// The glyph collections of a glyph run and a shaping result adopt it, so that the renderer can
/// hand their memory to Core without a copy. The element type of a conforming collection must be
/// the one that the renderer pairs with the raw type: `GlyphID`, `CGPoint` (`TRPoint`) or
/// `CGFloat` (`TRFloat`).
protocol CoreBacked {
    /// The memory of Core that holds the elements, which stays valid as long as the collection.
    var coreBase: UnsafeRawPointer? { get }
}
