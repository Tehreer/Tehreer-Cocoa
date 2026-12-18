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
import CoreGraphics

class IntrinsicCollection<T> {
    var count: Int {
        get {
            fatalError()
        }
    }

    func item(at index: Int) -> T {
        fatalError()
    }

    /// Returns the memory that Core keeps for a range of the elements, if this collection reads
    /// it and its elements are of the requested type, or `nil` otherwise.
    func coreBuffer<Raw>(of type: Raw.Type, in range: Range<Int>) -> UnsafeBufferPointer<Raw>? {
        return nil
    }
}

final class IntrinsicWrapCollection<Base, Element>: IntrinsicCollection<Element>
    where Base: RandomAccessCollection,
          Base.Index == Int,
          Base.Element == Element {
    let base: Base

    init(base: Base) {
        self.base = base
    }

    override var count: Int {
        return base.count
    }

    override func item(at index: Int) -> Element {
        return base[index]
    }
}
