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

internal import Tehreer

extension FontFeature {
    init(coreValue: TROpenTypeFeature) {
        self.init(tag: SFNTTag(rawValue: coreValue.tag)!, value: Int(coreValue.value))
    }

    var coreValue: TROpenTypeFeature {
        return TROpenTypeFeature(tag: tag.rawValue, value: UInt32(clamping: value))
    }
}

extension Set where Element == FontFeature {
    init(coreValues: UnsafePointer<TROpenTypeFeature>?, count: TRUInteger) {
        let items = UnsafeBufferPointer(start: coreValues, count: Int(count))
        self.init(items.lazy.map { FontFeature(coreValue: $0) })
    }

    /// The features in the order of their tags and values. Core compares features in their order
    /// and applies the last one of a tag, while equal sets can give their elements in different
    /// orders.
    var coreValues: [TROpenTypeFeature] {
        return map { $0.coreValue }.sorted { ($0.tag, $0.value) < ($1.tag, $1.value) }
    }
}
