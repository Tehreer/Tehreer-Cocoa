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

import CoreGraphics
import Foundation
import UIKit

extension TRAttribute {
    /// Creates an attribute of the type, whose value is set by the closure.
    init(type: Int, _ assign: (inout TRAttributeValue) -> Void) {
        self.init()
        self.type = TRAttributeType(type)

        assign(&value)
    }

    static func typeface(_ typeface: TRTypefaceRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeTypeface)) { $0.typeface = typeface }
    }

    static func typeSize(_ size: CGFloat) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeTypeSize)) { $0.typeSize = TRFloat(max(size, 0.0)) }
    }

    static func scaleX(_ scale: CGFloat) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeScaleX)) { $0.scaleX = TRFloat(scale) }
    }

    static func scaleY(_ scale: CGFloat) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeScaleY)) { $0.scaleY = TRFloat(scale) }
    }

    static func baselineOffset(_ offset: CGFloat) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeBaselineOffset)) { $0.baselineOffset = TRFloat(offset) }
    }

    static func obliqueness(_ skew: CGFloat) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeObliqueness)) { $0.obliqueness = TRFloat(skew) }
    }

    static func replacement(_ replacement: TRReplacementRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeReplacement)) { $0.replacement = replacement }
    }

    static func foregroundColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeForegroundColor)) { $0.foregroundColor = color.coreValue }
    }

    static func backgroundColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeBackgroundColor)) { $0.backgroundColor = color.coreValue }
    }

    static func underline() -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeUnderline)) { $0.underline = 1 }
    }

    static func strikethrough() -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeStrikethrough)) { $0.strikethrough = 1 }
    }

    static func decorationColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeDecorationColor)) { $0.decorationColor = color.coreValue }
    }

    static func language(_ tag: SFNTTag) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeLanguage)) { $0.language = tag.rawValue }
    }

    static func fontFeatures(_ features: TRFontFeaturesRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeFontFeatures)) { $0.fontFeatures = features }
    }

    static func number(_ type: Int, _ amount: CGFloat, _ assign: (inout TRAttributeValue, TRFloat) -> Void) -> TRAttribute {
        return TRAttribute(type: type) { assign(&$0, TRFloat(amount)) }
    }

    static func textAlignment(_ alignment: TextAlignment) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeTextAlignment)) { $0.textAlignment = alignment.coreValue }
    }

    static func firstIndentLineCount(_ count: Int) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeFirstIndentLineCount)) {
            $0.firstIndentLineCount = TRUInteger(max(count, 0))
        }
    }

    /// The default attributes of Core from those of the wrapper, noting the typeface.
    static func defaults(from attributes: [Attribute], objects: inout CoreTextObjects) -> [TRAttribute] {
        var result: [TRAttribute] = []

        for attribute in attributes {
            switch attribute {
            case .typeface(let typeface):
                result.append(.typeface(typeface.core))
                objects.typefaces[typeface.core] = typeface
            case .typeSize(let size):
                result.append(.typeSize(size))
            case .scaleX(let scale):
                result.append(.scaleX(scale))
            case .scaleY(let scale):
                result.append(.scaleY(scale))
            case .baselineOffset(let offset):
                result.append(.baselineOffset(offset))
            case .obliqueness(let skew):
                result.append(.obliqueness(skew))
            default:
                break
            }
        }

        return result
    }
}

extension Attribute.Name {
    /// The type of the attribute of Core.
    var coreType: Int {
        switch self {
        case .typeface: return Int(TRAttributeTypeface)
        case .typeSize: return Int(TRAttributeTypeSize)
        case .scaleX: return Int(TRAttributeScaleX)
        case .scaleY: return Int(TRAttributeScaleY)
        case .baselineOffset: return Int(TRAttributeBaselineOffset)
        case .obliqueness: return Int(TRAttributeObliqueness)
        case .replacement: return Int(TRAttributeReplacement)
        case .foregroundColor: return Int(TRAttributeForegroundColor)
        case .backgroundColor: return Int(TRAttributeBackgroundColor)
        case .underline: return Int(TRAttributeUnderline)
        case .strikethrough: return Int(TRAttributeStrikethrough)
        case .decorationColor: return Int(TRAttributeDecorationColor)
        case .language: return Int(TRAttributeLanguage)
        case .fontFeatures: return Int(TRAttributeFontFeatures)
        case .textAlignment: return Int(TRAttributeTextAlignment)
        case .firstLineHeadIndent: return Int(TRAttributeFirstLineHeadIndent)
        case .headIndent: return Int(TRAttributeHeadIndent)
        case .tailIndent: return Int(TRAttributeTailIndent)
        case .firstIndentLineCount: return Int(TRAttributeFirstIndentLineCount)
        case .paragraphSpacingBefore: return Int(TRAttributeParagraphSpacingBefore)
        case .paragraphSpacing: return Int(TRAttributeParagraphSpacing)
        case .lineHeightMultiple: return Int(TRAttributeLineHeightMultiple)
        case .minimumLineHeight: return Int(TRAttributeMinimumLineHeight)
        case .maximumLineHeight: return Int(TRAttributeMaximumLineHeight)
        case .lineSpacing: return Int(TRAttributeLineSpacing)
        }
    }
}
