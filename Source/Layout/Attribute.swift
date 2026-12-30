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

import CoreGraphics
import Foundation
import UIKit

/// An attribute of a range of text, with its value. A `Typesetter` is given these, and hands them
/// back.
///
/// A number or a color that is read back can differ slightly from the one that was set.
public enum Attribute: Sendable {
    /// The typeface of the text.
    case typeface(Typeface)
    /// The size of the em square.
    case typeSize(CGFloat)
    /// The horizontal scale of the glyphs, which is 1.0 by default.
    case scaleX(CGFloat)
    /// The vertical scale of the glyphs, which is 1.0 by default.
    case scaleY(CGFloat)
    /// The distance that the text is raised above its baseline.
    case baselineOffset(CGFloat)
    /// The slant of the glyphs: a positive value leans to the right, as italic text does.
    case obliqueness(CGFloat)
    /// The content that is shown in place of the text. Set it on a single character, ideally the
    /// object replacement character `U+FFFC`, as a line can break inside a longer range. A space or
    /// a newline under it is still treated as one.
    case replacement(any TextReplacement)
    /// The color that the text is painted with.
    case foregroundColor(UIColor)
    /// The color that is filled behind the text.
    case backgroundColor(UIColor)
    /// Whether a line is drawn below the text. `false` draws none, even where a default draws one.
    case underline(Bool)
    /// Whether a line is drawn through the text. `false` draws none, even where a default draws one.
    case strikethrough(Bool)
    /// The color of the underline and of the strikethrough.
    case decorationColor(UIColor)
    /// The OpenType language tag of the text, which `ShapingEngine.languageTag(forName:)` makes
    /// from a name in the form of BCP 47.
    case language(SFNTTag)
    /// The OpenType feature settings. If there are many values for the same feature, the greatest
    /// one is used.
    case fontFeatures(Set<FontFeature>)
    /// The address that the text links to.
    case link(URL)
    /// The alignment of the lines. This and the ones below apply to whole paragraphs.
    case textAlignment(TextAlignment)
    /// The indent of the first lines at the leading edge.
    case firstLineHeadIndent(CGFloat)
    /// The indent of the other lines at the leading edge.
    case headIndent(CGFloat)
    /// The indent at the trailing edge, as in `NSParagraphStyle`.
    case tailIndent(CGFloat)
    /// The number of lines that use the first line indent.
    case firstIndentLineCount(Int)
    /// The space before the paragraph.
    case paragraphSpacingBefore(CGFloat)
    /// The space after the paragraph.
    case paragraphSpacing(CGFloat)
    /// The factor that scales the height of the lines.
    case lineHeightMultiple(CGFloat)
    /// The least height of a line.
    case minimumLineHeight(CGFloat)
    /// The greatest height of a line.
    case maximumLineHeight(CGFloat)
    /// The extra space below each line.
    case lineSpacing(CGFloat)

    /// Which attribute it is, without a value, to read or to remove one.
    public enum Name: CaseIterable, Sendable {
        case typeface, typeSize, scaleX, scaleY, baselineOffset, obliqueness, replacement
        case foregroundColor, backgroundColor, underline, strikethrough, decorationColor
        case language, fontFeatures, link
        case textAlignment, firstLineHeadIndent, headIndent, tailIndent, firstIndentLineCount
        case paragraphSpacingBefore, paragraphSpacing, lineHeightMultiple, minimumLineHeight
        case maximumLineHeight, lineSpacing
    }

    public var name: Name {
        switch self {
        case .typeface: return .typeface
        case .typeSize: return .typeSize
        case .scaleX: return .scaleX
        case .scaleY: return .scaleY
        case .baselineOffset: return .baselineOffset
        case .obliqueness: return .obliqueness
        case .replacement: return .replacement
        case .foregroundColor: return .foregroundColor
        case .backgroundColor: return .backgroundColor
        case .underline: return .underline
        case .strikethrough: return .strikethrough
        case .decorationColor: return .decorationColor
        case .language: return .language
        case .fontFeatures: return .fontFeatures
        case .link: return .link
        case .textAlignment: return .textAlignment
        case .firstLineHeadIndent: return .firstLineHeadIndent
        case .headIndent: return .headIndent
        case .tailIndent: return .tailIndent
        case .firstIndentLineCount: return .firstIndentLineCount
        case .paragraphSpacingBefore: return .paragraphSpacingBefore
        case .paragraphSpacing: return .paragraphSpacing
        case .lineHeightMultiple: return .lineHeightMultiple
        case .minimumLineHeight: return .minimumLineHeight
        case .maximumLineHeight: return .maximumLineHeight
        case .lineSpacing: return .lineSpacing
        }
    }
}

extension Attribute: Equatable {
    /// Returns whether two attributes are the same one with the same value. A typeface and a text
    /// replacement are equal if they are the same object.
    public static func == (lhs: Attribute, rhs: Attribute) -> Bool {
        return lhs.name == rhs.name && lhs.comparedValue == rhs.comparedValue
    }

    private var comparedValue: AnyHashable {
        switch self {
        case .typeface(let typeface): return ObjectIdentifier(typeface)
        case .replacement(let replacement): return ObjectIdentifier(replacement)
        case .typeSize(let amount), .scaleX(let amount), .scaleY(let amount),
             .baselineOffset(let amount), .obliqueness(let amount),
             .firstLineHeadIndent(let amount), .headIndent(let amount), .tailIndent(let amount),
             .paragraphSpacingBefore(let amount), .paragraphSpacing(let amount),
             .lineHeightMultiple(let amount), .minimumLineHeight(let amount),
             .maximumLineHeight(let amount), .lineSpacing(let amount):
            return amount
        case .foregroundColor(let color), .backgroundColor(let color), .decorationColor(let color):
            return color
        case .underline(let isDrawn), .strikethrough(let isDrawn): return isDrawn
        case .language(let tag): return tag
        case .fontFeatures(let features): return features
        case .link(let url): return url
        case .textAlignment(let alignment): return alignment
        case .firstIndentLineCount(let count): return count
        }
    }
}

// The conversions from and to the attributes of an attributed string.
extension Attribute {
    /// The attributes that stand for those of an attributed string, other than its paragraph
    /// style. The keys that Core has nothing for are left out.
    static func list(from dictionary: [NSAttributedString.Key: Any]) -> [Attribute] {
        var result: [Attribute] = []

        func add<Value>(_ key: NSAttributedString.Key, _ make: (Value) -> Attribute) {
            if let value = dictionary[key] as? Value {
                result.append(make(value))
            }
        }

        func addNumber(_ key: NSAttributedString.Key, _ make: (CGFloat) -> Attribute) {
            if let number = dictionary[key] as? NSNumber, let value = CGFloat(exactly: number) {
                result.append(make(value))
            }
        }

        add(.typeface, Attribute.typeface)
        addNumber(.typeSize, Attribute.typeSize)
        addNumber(.scaleX, Attribute.scaleX)
        addNumber(.scaleY, Attribute.scaleY)
        addNumber(.baselineOffset, Attribute.baselineOffset)
        addNumber(.obliqueness, Attribute.obliqueness)
        add(.replacement, Attribute.replacement)
        add(.foregroundColor, Attribute.foregroundColor)
        add(.backgroundColor, Attribute.backgroundColor)
        addNumber(.underlineStyle) { .underline($0 != 0) }
        addNumber(.strikethroughStyle) { .strikethrough($0 != 0) }
        add(.language) { (name: String) in .language(ShapingEngine.languageTag(forName: name)) }
        add(.fontFeatures, Attribute.fontFeatures)

        // A link can be given as a string too.
        let link = dictionary[.link]

        if let url = (link as? URL) ?? (link as? String).flatMap({ URL(string: $0) }) {
            result.append(.link(url))
        }

        // Core has one color for both decorations.
        let color = dictionary[.underlineColor] ?? dictionary[.strikethroughColor]

        if let color = color as? UIColor {
            result.append(.decorationColor(color))
        }

        return result
    }

    /// The attributes that stand for a paragraph style. The alignment is always there, as the
    /// default is the natural one, while the others are left out when they are zero.
    static func list(of style: NSParagraphStyle) -> [Attribute] {
        let alignment: TextAlignment

        switch style.alignment {
        case .left: alignment = .left
        case .center: alignment = .center
        case .right: alignment = .right
        default: alignment = .leading
        }

        var result: [Attribute] = [.textAlignment(alignment)]

        func add(_ amount: CGFloat, _ make: (CGFloat) -> Attribute) {
            if amount != 0.0 {
                result.append(make(amount))
            }
        }

        add(style.firstLineHeadIndent, Attribute.firstLineHeadIndent)
        add(style.headIndent, Attribute.headIndent)
        add(style.tailIndent, Attribute.tailIndent)
        add(style.paragraphSpacingBefore, Attribute.paragraphSpacingBefore)
        add(style.paragraphSpacing, Attribute.paragraphSpacing)
        add(style.lineHeightMultiple, Attribute.lineHeightMultiple)
        add(style.minimumLineHeight, Attribute.minimumLineHeight)
        add(style.maximumLineHeight, Attribute.maximumLineHeight)
        add(style.lineSpacing, Attribute.lineSpacing)

        return result
    }

    /// The attributes of an attributed string that stand for these. The language and the number of
    /// first indent lines have no counterpart that can be made from them, and are left out.
    static func dictionary(from attributes: [Attribute]) -> [NSAttributedString.Key: Any] {
        var result: [NSAttributedString.Key: Any] = [:]
        var paragraphStyle: NSMutableParagraphStyle?

        func style() -> NSMutableParagraphStyle {
            if paragraphStyle == nil {
                paragraphStyle = NSMutableParagraphStyle()
            }

            return paragraphStyle!
        }

        for attribute in attributes {
            switch attribute {
            case .typeface(let typeface): result[.typeface] = typeface
            case .typeSize(let size): result[.typeSize] = size
            case .scaleX(let scale): result[.scaleX] = scale
            case .scaleY(let scale): result[.scaleY] = scale
            case .baselineOffset(let offset): result[.baselineOffset] = offset
            case .obliqueness(let skew): result[.obliqueness] = skew
            case .replacement(let replacement): result[.replacement] = replacement
            case .foregroundColor(let color): result[.foregroundColor] = color
            case .backgroundColor(let color): result[.backgroundColor] = color
            case .underline(let isDrawn):
                result[.underlineStyle] = isDrawn ? NSUnderlineStyle.single.rawValue : 0
            case .strikethrough(let isDrawn):
                result[.strikethroughStyle] = isDrawn ? NSUnderlineStyle.single.rawValue : 0
            case .decorationColor(let color):
                result[.underlineColor] = color
                result[.strikethroughColor] = color
            case .fontFeatures(let features): result[.fontFeatures] = features
            case .link(let url): result[.link] = url
            case .textAlignment(let alignment):
                switch alignment {
                case .left: style().alignment = .left
                case .center: style().alignment = .center
                case .right: style().alignment = .right
                case .leading, .trailing: style().alignment = .natural
                }
            case .firstLineHeadIndent(let amount): style().firstLineHeadIndent = amount
            case .headIndent(let amount): style().headIndent = amount
            case .tailIndent(let amount): style().tailIndent = amount
            case .paragraphSpacingBefore(let amount): style().paragraphSpacingBefore = amount
            case .paragraphSpacing(let amount): style().paragraphSpacing = amount
            case .lineHeightMultiple(let amount): style().lineHeightMultiple = amount
            case .minimumLineHeight(let amount): style().minimumLineHeight = amount
            case .maximumLineHeight(let amount): style().maximumLineHeight = amount
            case .lineSpacing(let amount): style().lineSpacing = amount
            case .language, .firstIndentLineCount:
                break
            }
        }

        if let paragraphStyle = paragraphStyle {
            result[.paragraphStyle] = paragraphStyle
        }

        return result
    }
}
