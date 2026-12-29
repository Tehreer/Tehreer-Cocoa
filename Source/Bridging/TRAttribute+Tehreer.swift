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

    static func typeface(_ trTypeface: TRTypefaceRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeTypeface)) { $0.typeface = trTypeface }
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

    static func replacement(_ trReplacement: TRReplacementRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeReplacement)) { $0.replacement = trReplacement }
    }

    static func foregroundColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeForegroundColor)) { $0.foregroundColor = color.coreValue }
    }

    static func backgroundColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeBackgroundColor)) { $0.backgroundColor = color.coreValue }
    }

    static func underline(_ isDrawn: Bool) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeUnderline)) { $0.underline = isDrawn ? 1 : 0 }
    }

    static func strikethrough(_ isDrawn: Bool) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeStrikethrough)) { $0.strikethrough = isDrawn ? 1 : 0 }
    }

    static func decorationColor(_ color: UIColor) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeDecorationColor)) { $0.decorationColor = color.coreValue }
    }

    static func language(_ tag: SFNTTag) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeLanguage)) { $0.language = tag.rawValue }
    }

    static func fontFeatures(_ trFontFeatures: TRFontFeaturesRef) -> TRAttribute {
        return TRAttribute(type: Int(TRAttributeFontFeatures)) { $0.fontFeatures = trFontFeatures }
    }

    /// The attribute of a link, which Core retains once it is set.
    static func link(_ url: NSURL) -> TRAttribute {
        return TRAttribute(type: TRCustomAttributeInfo.linkType) {
            $0.custom = UnsafeRawPointer(Unmanaged.passUnretained(url).toOpaque())
        }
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

    /// An attribute of Core, with what was made for it. The latter has to be kept alive until Core
    /// has taken the attribute, which it then retains.
    typealias Converted = (value: TRAttribute, owner: AnyObject?)

    /// The attribute of Core that stands for one of the wrapper, noting in `objects` what it refers
    /// to. It is `nil` if the attribute could not be made.
    static func make(_ attribute: Attribute, objects: inout CoreTextObjects) -> Converted? {
        let type = attribute.name.coreType

        switch attribute {
        case .typeface(let typeface):
            objects.typefaces[typeface.trTypeface] = typeface
            return (.typeface(typeface.trTypeface), nil)
        case .typeSize(let size):
            return (.typeSize(size), nil)
        case .scaleX(let scale):
            return (.scaleX(scale), nil)
        case .scaleY(let scale):
            return (.scaleY(scale), nil)
        case .baselineOffset(let offset):
            return (.baselineOffset(offset), nil)
        case .obliqueness(let skew):
            return (.obliqueness(skew), nil)
        case .replacement(let replacement):
            guard let trReplacement = ReplacementManager.shared.trReplacement(for: replacement) else {
                return nil
            }

            objects.replacements[UnsafeRawPointer(trReplacement)] = replacement
            return (.replacement(trReplacement), nil)
        case .foregroundColor(let color):
            return (.foregroundColor(color), nil)
        case .backgroundColor(let color):
            return (.backgroundColor(color), nil)
        case .underline(let isDrawn):
            return (.underline(isDrawn), nil)
        case .strikethrough(let isDrawn):
            return (.strikethrough(isDrawn), nil)
        case .decorationColor(let color):
            return (.decorationColor(color), nil)
        case .language(let tag):
            return (.language(tag), nil)
        case .fontFeatures(let dictionary):
            guard let features = FontFeaturesOwner(dictionary) else {
                return nil
            }

            return (.fontFeatures(features.trFontFeatures), features)
        case .link(let url):
            let address = url as NSURL
            return (.link(address), address)
        case .textAlignment(let alignment):
            return (.textAlignment(alignment), nil)
        case .firstLineHeadIndent(let amount):
            return (.number(type, amount) { $0.firstLineHeadIndent = $1 }, nil)
        case .headIndent(let amount):
            return (.number(type, amount) { $0.headIndent = $1 }, nil)
        case .tailIndent(let amount):
            return (.number(type, amount) { $0.tailIndent = $1 }, nil)
        case .firstIndentLineCount(let count):
            return (.firstIndentLineCount(count), nil)
        case .paragraphSpacingBefore(let amount):
            return (.number(type, amount) { $0.paragraphSpacingBefore = $1 }, nil)
        case .paragraphSpacing(let amount):
            return (.number(type, amount) { $0.paragraphSpacing = $1 }, nil)
        case .lineHeightMultiple(let amount):
            return (.number(type, amount) { $0.lineHeightMultiple = $1 }, nil)
        case .minimumLineHeight(let amount):
            return (.number(type, amount) { $0.minimumLineHeight = $1 }, nil)
        case .maximumLineHeight(let amount):
            return (.number(type, amount) { $0.maximumLineHeight = $1 }, nil)
        case .lineSpacing(let amount):
            return (.number(type, amount) { $0.lineSpacing = $1 }, nil)
        }
    }

    /// The default attributes of Core from those of the wrapper. A replacement is left out, as it
    /// would stand for the whole of each paragraph.
    static func defaults(from attributes: [Attribute], objects: inout CoreTextObjects) -> [Converted] {
        return attributes.compactMap { (attribute) in
            if case .replacement = attribute {
                return nil
            }

            return make(attribute, objects: &objects)
        }
    }
}

/// Font features of Core, which are released along with this.
private final class FontFeaturesOwner {
    let trFontFeatures: TRFontFeaturesRef

    init?(_ features: [SFNTTag: Int]) {
        let items = features.map { TROpenTypeFeature(
            tag: $0.key.rawValue,
            value: UInt32(clamping: max($0.value, 0))
        ) }

        guard let trFontFeatures = TRFontFeaturesCreate(items, TRUInteger(items.count)) else {
            return nil
        }

        self.trFontFeatures = trFontFeatures
    }

    deinit {
        TRFontFeaturesRelease(trFontFeatures)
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
        case .link: return TRCustomAttributeInfo.linkType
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
