//
// Copyright (C) 2026 Muhammad Tayyab Akram
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

internal import Tehreer

import Foundation

extension TRCustomAttributeInfo {
    /// The type of the link attribute, whose value is an `NSURL`.
    static var linkType: Int {
        return Int(TRAttributeFirstCustom)
    }

    /// Registers the attributes of the wrapper, when it is first read. Core takes them only once, and
    /// only before the first typesetter is created, so this is read before creating one.
    static let registerAttributes: Void = {
        // The order gives the types, starting at `TRAttributeFirstCustom`.
        var attributes = [TRCustomAttributeInfo.link]
        let isRegistered = TRAttributeRegisterCustom(&attributes, TRUInteger(attributes.count))

        precondition(isRegistered != 0, "The attributes of TehreerCocoa could not be registered.")
    }()

    private static var link: TRCustomAttributeInfo {
        var info = TRCustomAttributeInfo()
        info.scope = TRAttributeScope(TRAttributeScopeCharacter)
        // The glyph runs give the link, so they are split where it changes.
        info.group = TRAttributeGroup(TRAttributeGroupPaint)
        info.equal = { (first, second) in
            let first = Unmanaged<NSURL>.fromOpaque(first!).takeUnretainedValue()
            let second = Unmanaged<NSURL>.fromOpaque(second!).takeUnretainedValue()

            return first.isEqual(second) ? 1 : 0
        }
        info.retain = { (value) in
            _ = Unmanaged<NSURL>.fromOpaque(value!).retain()
        }
        info.release = { (value) in
            Unmanaged<NSURL>.fromOpaque(value!).release()
        }

        return info
    }
}
