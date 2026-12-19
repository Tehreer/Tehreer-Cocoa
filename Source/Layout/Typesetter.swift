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
import UIKit

/// The typefaces and replacements of a text that has been given to Core, which Core hands back as
/// pointers.
struct CoreTextObjects: @unchecked Sendable {
    var typefaces: [TRTypefaceRef: Typeface] = [:]
    var replacements: [UnsafeRawPointer: TextReplacement] = [:]
}

/// What a `Typesetter` and its copies share: the typesetter of Core and what goes along with it.
/// A typesetter edits it only when it is the sole owner, so the copies of a typesetter never see an
/// edit of each other.
// Unchecked because a storage is edited only by its sole owner, so the storage that is shared is
// only read, which Core allows from many threads. The caches that the reads fill are locked.
final class TypesetterStorage: @unchecked Sendable {
    let core: TRTypesetterRef

    /// Whether Core can edit the text, which only a text made for editing can.
    let isMutable: Bool

    var objects: CoreTextObjects

    // The attributed string that the text was made from, which has the attributes that Core does
    // not know, such as links. It is dropped when the text is edited.
    var source: NSAttributedString?

    // The replacements of Core that are made for the replacements of the wrapper. One is made for
    // each of them, so that Core takes the ranges of it as a single run if nothing else changes.
    var replacementCores: [ObjectIdentifier: TRReplacementRef] = [:]

    var isEditing = false

    private(set) var stringCache = Lazy<String>()
    private(set) var attributedStringCache = Lazy<NSAttributedString>()

    /// Takes over the reference of the typesetter of Core.
    init(core: TRTypesetterRef, isMutable: Bool, objects: CoreTextObjects, source: NSAttributedString?) {
        self.core = core
        self.isMutable = isMutable
        self.objects = objects
        self.source = source
    }

    deinit {
        // The text holds the replacements too.
        for replacement in replacementCores.values {
            TRReplacementRelease(replacement)
        }

        TRTypesetterRelease(core)
    }

    /// Makes a storage that can be edited, with the same text.
    func makeMutableCopy() -> TypesetterStorage {
        return TypesetterStorage(
            core: TRTypesetterCreateMutableCopy(core)!,
            isMutable: true,
            objects: objects,
            source: source
        )
    }

    /// Forgets what is derived from the text, after it is edited.
    func didEdit() {
        source = nil
        stringCache = Lazy()
        attributedStringCache = Lazy()
    }
}

/// The `Typesetter` structure represents the text of Core: UTF-16 code units along with the
/// attributes of their ranges, such as typeface, type size, colors, decorations, language and font
/// features. A typesetter lays out a text.
///
/// A typesetter is a value. A copy of it is independent: editing one never changes another, so a
/// text that is shared stays the same for those who use it. Copies can be used and edited from
/// different threads, but one variable cannot, as with an `Array`: it must not be changed while
/// another thread reads or changes it, because the check that the text is not shared is not
/// synchronized. Declare it with `var` to edit it. The first edit of a copy that shares its text with another
/// makes a copy of the text, which takes time in proportion to its length; the edits after it
/// change the text in place.
///
/// A text that was made from a string or an attributed string is not editable in Core until it is
/// edited the first time, which makes a copy of it in the same way.
public struct Typesetter: @unchecked Sendable {
    // The storage is only edited while it is not shared, see `makeEditable()`.
    var storage: TypesetterStorage

    /// The default attributes that fill in what the text does not set. Only `.typeface`,
    /// `.typeSize`, `.scaleX`, `.scaleY`, `.baselineOffset` and `.obliqueness` are looked at.
    public let defaultAttributes: [NSAttributedString.Key: Any]

    init(storage: TypesetterStorage, defaultAttributes: [NSAttributedString.Key: Any]) {
        self.storage = storage
        self.defaultAttributes = defaultAttributes
    }

    var core: TRTypesetterRef {
        return storage.core
    }

    var objects: CoreTextObjects {
        return storage.objects
    }

    /// Creates a typesetter of an empty text, which can be edited.
    ///
    /// - Parameter defaultAttributes: The default attributes that should be applied on the text.
    public init(defaultAttributes: [NSAttributedString.Key: Any]) {
        var objects = CoreTextObjects()
        let defaults = TRAttribute.defaults(from: defaultAttributes, objects: &objects)
        let core = TRTypesetterCreateMutable(
            TRStringEncoding(TRStringEncodingUTF16),
            defaults,
            TRUInteger(defaults.count)
        )

        self.init(
            storage: TypesetterStorage(core: core!, isMutable: true, objects: objects, source: nil),
            defaultAttributes: defaultAttributes
        )
    }

    /// Creates a typesetter of the string, which has no attributes.
    ///
    /// - Parameters:
    ///   - string: The string of the text.
    ///   - defaultAttributes: The default attributes that should be applied on the text.
    public init(string: String, defaultAttributes: [NSAttributedString.Key: Any]) {
        var objects = CoreTextObjects()
        let defaults = TRAttribute.defaults(from: defaultAttributes, objects: &objects)
        let units = Array(string.utf16)
        let core = units.withUnsafeBufferPointer { (pointer) in
            TRTypesetterCreate(
                pointer.baseAddress,
                TRUInteger(pointer.count),
                TRStringEncoding(TRStringEncodingUTF16),
                defaults,
                TRUInteger(defaults.count)
            )
        }

        self.init(
            storage: TypesetterStorage(core: core!, isMutable: false, objects: objects, source: nil),
            defaultAttributes: defaultAttributes
        )
    }

    /// Creates a typesetter of the attributed string. The attributes that Core knows are set on the
    /// ranges: the keys of `NSAttributedString.Key` that are listed in `setAttribute(_:value:in:)`.
    ///
    /// - Parameters:
    ///   - text: The text that needs to be typeset.
    ///   - defaultAttributes: The default attributes that should be applied on the text.
    public init(text attributedString: NSAttributedString, defaultAttributes: [NSAttributedString.Key: Any]) {
        var editable = Typesetter(defaultAttributes: defaultAttributes)

        // A change of an attribute shapes its paragraph again unless it is made in a batch, which
        // shapes each paragraph once, at the end.
        editable.beginEditing()
        editable.append(attributedString.string)

        attributedString.enumerateAttributes(
            in: NSRange(location: 0, length: attributedString.length),
            options: []
        ) { (attributes, range, _) in
            editable.setAttributes(attributes, in: range.location ..< NSMaxRange(range))
        }

        editable.endEditing()

        let storage = TypesetterStorage(
            core: TRTypesetterCreateCopy(editable.core)!,
            isMutable: false,
            objects: editable.objects,
            source: attributedString.copy() as? NSAttributedString
        )

        self.init(storage: storage, defaultAttributes: defaultAttributes)
    }

    /// The number of UTF-16 code units in this text.
    public var length: Int {
        return Int(TRTypesetterGetLength(core))
    }

    /// The string of this text.
    ///
    /// The string is made the first time it is asked for after the text is edited.
    public var string: String {
        return storage.stringCache.get { string(in: 0 ..< length) ?? "" }
    }

    /// Returns the string of a range of this text.
    ///
    /// - Parameter range: The UTF-16 range in this text.
    /// - Returns: The string of the range, or `nil` if the range is not within the text.
    public func string(in range: Range<Int>) -> String? {
        guard range.lowerBound >= 0 && range.upperBound <= length else {
            return nil
        }

        var units = [UInt16](repeating: 0, count: range.count)
        let isCopied = TRTypesetterGetCodeUnits(
            core,
            TRUInteger(range.lowerBound),
            TRUInteger(range.count),
            &units
        )

        return isCopied != 0 ? String(decoding: units, as: UTF16.self) : nil
    }

    /// The attributed string of this text. It is the one that this text was made from, if it was,
    /// and otherwise it is made of the attributes of Core.
    public var attributedString: NSAttributedString {
        if let source = storage.source {
            return source
        }

        return storage.attributedStringCache.get { makeAttributedString() }
    }

    /// Returns the attributes at an index, and how many code units they apply to.
    ///
    /// - Parameter index: The index of a UTF-16 code unit.
    /// - Returns: The attributes that the code unit has, along with the length of the run, starting
    ///            at the index, over which they stay the same. It is `nil` if the index is not
    ///            within the text.
    public func attributes(at index: Int) -> (attributes: [NSAttributedString.Key: Any], length: Int)? {
        guard index >= 0 else {
            return nil
        }

        var length: TRUInteger = 0
        guard let list = TRTypesetterCopyAttributes(core, TRUInteger(index), &length) else {
            return nil
        }
        defer { TRAttributeListRelease(list) }

        var attributes: [NSAttributedString.Key: Any] = [:]
        var paragraphStyle: NSMutableParagraphStyle?

        func style() -> NSMutableParagraphStyle {
            if paragraphStyle == nil {
                paragraphStyle = NSMutableParagraphStyle()
            }

            return paragraphStyle!
        }

        for itemIndex in 0 ..< TRAttributeListGetCount(list) {
            guard let item = TRAttributeListGetItem(list, itemIndex) else {
                continue
            }

            let value = item.pointee.value

            switch Int(item.pointee.type) {
            case Int(TRAttributeTypeface):
                attributes[.typeface] = objects.typefaces[value.typeface] ?? Typeface(retaining: value.typeface)
            case Int(TRAttributeTypeSize):
                attributes[.typeSize] = CGFloat(value.typeSize)
            case Int(TRAttributeScaleX):
                attributes[.scaleX] = CGFloat(value.scaleX)
            case Int(TRAttributeScaleY):
                attributes[.scaleY] = CGFloat(value.scaleY)
            case Int(TRAttributeBaselineOffset):
                attributes[.baselineOffset] = CGFloat(value.baselineOffset)
            case Int(TRAttributeObliqueness):
                attributes[.obliqueness] = CGFloat(value.obliqueness)
            case Int(TRAttributeReplacement):
                attributes[.replacement] = objects.replacements[UnsafeRawPointer(value.replacement)]
            case Int(TRAttributeForegroundColor):
                attributes[.foregroundColor] = UIColor(coreValue: value.foregroundColor)
            case Int(TRAttributeBackgroundColor):
                attributes[.backgroundColor] = UIColor(coreValue: value.backgroundColor)
            case Int(TRAttributeUnderline):
                attributes[.underlineStyle] = value.underline != 0 ? NSUnderlineStyle.single.rawValue : 0
            case Int(TRAttributeStrikethrough):
                attributes[.strikethroughStyle] = value.strikethrough != 0 ? NSUnderlineStyle.single.rawValue : 0
            case Int(TRAttributeDecorationColor):
                attributes[.underlineColor] = UIColor(coreValue: value.decorationColor)
                attributes[.strikethroughColor] = UIColor(coreValue: value.decorationColor)
            case Int(TRAttributeFontFeatures):
                attributes[.fontFeatures] = Typesetter.makeFeatures(of: value.fontFeatures)
            case Int(TRAttributeTextAlignment):
                switch TextAlignment(coreValue: value.textAlignment) {
                case .left:
                    style().alignment = .left
                case .center:
                    style().alignment = .center
                case .right:
                    style().alignment = .right
                case .leading, .trailing:
                    style().alignment = .natural
                }
            case Int(TRAttributeFirstLineHeadIndent):
                style().firstLineHeadIndent = CGFloat(value.firstLineHeadIndent)
            case Int(TRAttributeHeadIndent):
                style().headIndent = CGFloat(value.headIndent)
            case Int(TRAttributeTailIndent):
                style().tailIndent = CGFloat(value.tailIndent)
            case Int(TRAttributeParagraphSpacingBefore):
                style().paragraphSpacingBefore = CGFloat(value.paragraphSpacingBefore)
            case Int(TRAttributeParagraphSpacing):
                style().paragraphSpacing = CGFloat(value.paragraphSpacing)
            case Int(TRAttributeLineHeightMultiple):
                style().lineHeightMultiple = CGFloat(value.lineHeightMultiple)
            case Int(TRAttributeMinimumLineHeight):
                style().minimumLineHeight = CGFloat(value.minimumLineHeight)
            case Int(TRAttributeMaximumLineHeight):
                style().maximumLineHeight = CGFloat(value.maximumLineHeight)
            case Int(TRAttributeLineSpacing):
                style().lineSpacing = CGFloat(value.lineSpacing)
            default:
                break
            }
        }

        if let paragraphStyle = paragraphStyle {
            attributes[.paragraphStyle] = paragraphStyle
        }

        return (attributes, Int(length))
    }

    /// Finds the boundary of a given type that is next to a code unit index, according to Unicode
    /// Standard Annex #29 for graphemes and words, and the paragraph separators of the text for
    /// paragraphs. The start and the end of the text are boundaries of every type. It needs no
    /// typeface, and it is not available while a mutable typesetter is in an editing batch.
    ///
    /// - Parameters:
    ///   - index: The UTF-16 index to search from, which may be the length of the text.
    ///   - type: The type of the boundary.
    ///   - direction: The direction of the search.
    /// - Returns: The UTF-16 index of the boundary, or `nil` if there is none in that direction.
    public func findBoundary(
        from index: Int,
        type: BoundaryType,
        direction: BoundaryDirection
    ) -> Int? {
        guard index >= 0 else {
            return nil
        }

        let boundary = TRTypesetterFindBoundary(
            core,
            TRUInteger(index),
            type.coreValue,
            direction.coreValue
        )

        return boundary != TRUInteger.max ? Int(boundary) : nil
    }

    /// Gets the range of the segment of a given boundary type that contains a code unit, for
    /// example the word under a caret.
    ///
    /// - Parameters:
    ///   - index: The UTF-16 index that the segment contains, which may be the length of the text
    ///            and has an empty segment.
    ///   - type: The type of the boundary.
    /// - Returns: The range of the segment, or `nil` if the index is past the end of the text.
    public func boundaryRange(at index: Int, type: BoundaryType) -> Range<Int>? {
        guard index >= 0 else {
            return nil
        }

        let range = TRTypesetterGetBoundaryRange(core, TRUInteger(index), type.coreValue)

        return range.index != TRUInteger.max
            ? Int(range.index) ..< Int(range.index + range.length)
            : nil
    }

    private func makeAttributedString() -> NSAttributedString {
        let result = NSMutableAttributedString(string: string)
        var index = 0

        while index < length, let run = attributes(at: index), run.length > 0 {
            result.addAttributes(
                run.attributes,
                range: NSRange(location: index, length: run.length)
            )
            index += run.length
        }

        return result
    }

    private static func makeFeatures(of features: TRFontFeaturesRef?) -> [SFNTTag: Int] {
        guard let features = features, let items = TRFontFeaturesGetItemsPtr(features) else {
            return [:]
        }

        var result: [SFNTTag: Int] = [:]
        for item in UnsafeBufferPointer(
            start: items,
            count: Int(TRFontFeaturesGetCount(features))
        ) {
            result[SFNTTag(rawValue: item.tag)!] = Int(item.value)
        }

        return result
    }

    private func makeLine(_ line: TRComposedLineRef?) -> ComposedLine {
        guard let line = line else {
            fatalError("Could not make the line")
        }

        return ComposedLine(core: line, string: string, objects: objects)
    }

    /// Suggests a forward break index based on the specified range and the extent. The measurement
    /// proceeds from first UTF-16 code unit to last code unit. If there is still room after
    /// measuring all characters, then last index is returned. Otherwise, break index is returned.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range for break calculations.
    ///   - extent: The requested break extent.
    ///   - mode: The requested break mode.
    /// - Returns: The index (exclusive) that would cause the break.
    public func suggestForwardBreak(inCodeUnitRange codeUnitRange: Range<Int>, extent: CGFloat, breakMode: BreakMode) -> Int {
        precondition(!codeUnitRange.isEmpty, "The range to break is empty")
        precondition(codeUnitRange.lowerBound >= 0 && codeUnitRange.upperBound <= length, String.indexOutOfRange)

        return Int(TRTypesetterSuggestForwardBreak(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue
        ))
    }

    /// Suggests a forward break index based on the specified range and the extent. The measurement
    /// proceeds from first character to last character. If there is still room after measuring all
    /// characters, then last index is returned. Otherwise, break index is returned.
    ///
    /// - Parameters:
    ///   - characterRange: The character range for break calculations.
    ///   - extent: The requested break extent.
    ///   - mode: The requested break mode.
    /// - Returns: The index (exclusive) that would cause the break.
    public func suggestForwardBreak(inCharacterRange characterRange: Range<String.Index>, extent: CGFloat, breakMode: BreakMode) -> String.Index {
        let string = string
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)
        let breakIndex = suggestForwardBreak(inCodeUnitRange: codeUnitRange,
                                             extent: extent, breakMode: breakMode)

        return string.characterIndex(forUTF16Index: breakIndex)
    }

    /// Suggests a backward break index based on the specified range and the extent. The measurement
    /// proceeds from last UTF-16 code unit to first code unit. If there is still room after
    /// measuring all characters, then start index is returned. Otherwise, break index is returned.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range for break calculations.
    ///   - extent: The requested break extent.
    ///   - mode: The requested break mode.
    /// - Returns: The index (inclusive) that would cause the break.
    public func suggestBackwardBreak(inCodeUnitRange codeUnitRange: Range<Int>, extent: CGFloat, breakMode: BreakMode) -> Int {
        precondition(!codeUnitRange.isEmpty, "The range to break is empty")
        precondition(codeUnitRange.lowerBound >= 0 && codeUnitRange.upperBound <= length, String.indexOutOfRange)

        return Int(TRTypesetterSuggestBackwardBreak(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue
        ))
    }

    /// Suggests a backward break index based on the specified range and the extent. The measurement
    /// proceeds from last character to first character. If there is still room after measuring all
    /// characters, then start index is returned. Otherwise, break index is returned.
    ///
    /// - Parameters:
    ///   - characterRange: The character range for break calculations.
    ///   - extent: The requested break extent.
    ///   - mode: The requested break mode.
    /// - Returns: The index (inclusive) that would cause the break.
    public func suggestBackwardBreak(inCharacterRange characterRange: Range<String.Index>, extent: CGFloat, breakMode: BreakMode) -> String.Index {
        let string = string
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)
        let breakIndex = suggestBackwardBreak(inCodeUnitRange: codeUnitRange,
                                              extent: extent, breakMode: breakMode)

        return string.characterIndex(forUTF16Index: breakIndex)
    }

    /// Creates a simple line having the specified UTF-16 range, with all of its text in the order
    /// that it is shown.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range of the line in source string.
    ///   - layoutWidth: The width of the frame that the line is made for, or zero if there is none.
    ///                  The replacements that decide their room by the width of the frame get it
    ///                  from here.
    /// - Returns: The new line.
    public func makeSimpleLine(codeUnitRange: Range<Int>, layoutWidth: CGFloat = 0.0) -> ComposedLine {
        precondition(!codeUnitRange.isEmpty, "The range of a line is empty")

        return makeLine(TRTypesetterCreateSimpleLine(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(layoutWidth)
        ))
    }

    /// Creates a simple line having the specified character range.
    ///
    /// - Parameters:
    ///   - characterRange: The character range of the line in source string.
    ///   - layoutWidth: The width of the frame that the line is made for, or zero if there is none.
    /// - Returns: The new line.
    public func makeSimpleLine(characterRange: Range<String.Index>, layoutWidth: CGFloat = 0.0) -> ComposedLine {
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)

        return makeSimpleLine(codeUnitRange: codeUnitRange, layoutWidth: layoutWidth)
    }

    /// Creates a line of specified UTF-16 range, truncating it if it overflows the specified extent.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range of the line in source string.
    ///   - extent: The extent at which truncation will begin.
    ///   - breakMode: The truncation mode to be used on the line.
    ///   - truncationPlace: The place of truncation for the line.
    ///   - tokenString: The token string to indicate the line truncation.
    /// - Returns: The new line which is truncated if it overflows the `extent`.
    public func makeTruncatedLine(codeUnitRange: Range<Int>, extent: CGFloat,
                                  breakMode: BreakMode, truncationPlace: TruncationPlace,
                                  tokenString: String?) -> ComposedLine {
        precondition(!codeUnitRange.isEmpty, "The range of a line is empty")

        let units = tokenString.map { Array($0.utf16) }
        let token = units.map { (units) in
            units.withUnsafeBufferPointer { (pointer) in
                TRTypesetterCreateTruncationToken(
                    core,
                    TRUInteger(codeUnitRange.lowerBound),
                    TRUInteger(codeUnitRange.count),
                    truncationPlace.coreValue,
                    pointer.baseAddress,
                    TRUInteger(pointer.count),
                    TRStringEncoding(TRStringEncodingUTF16)
                )
            }
        } ?? TRTypesetterCreateTruncationToken(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            truncationPlace.coreValue,
            nil,
            0,
            TRStringEncoding(TRStringEncodingUTF16)
        )

        let tokenLine = makeLine(token)

        return makeTruncatedLine(codeUnitRange: codeUnitRange, extent: extent,
                                 breakMode: breakMode,
                                 truncationPlace: truncationPlace,
                                 tokenLine: tokenLine)
    }

    /// Creates a line of specified string range, truncating it if it overflows the specified extent.
    ///
    /// - Parameters:
    ///   - characterRange: The range of the line in source string.
    ///   - extent: The extent at which truncation will begin.
    ///   - breakMode: The truncation mode to be used on the line.
    ///   - truncationPlace: The place of truncation for the line.
    ///   - tokenString: The token string to indicate the line truncation.
    /// - Returns: The new line which is truncated if it overflows the `extent`.
    public func makeTruncatedLine(characterRange: Range<String.Index>, extent: CGFloat,
                                  breakMode: BreakMode, truncationPlace: TruncationPlace,
                                  tokenString: String?) -> ComposedLine {
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)

        return makeTruncatedLine(codeUnitRange: codeUnitRange, extent: extent,
                                 breakMode: breakMode, truncationPlace: truncationPlace,
                                 tokenString: tokenString)
    }

    /// Creates a line of specified UTF-16 range, truncating it if it overflows the specified extent.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range of the line in source string.
    ///   - extent: The extent at which truncation will begin.
    ///   - breakMode: The truncation mode to be used on the line.
    ///   - truncationPlace: The place of truncation for the line.
    ///   - tokenLine: The token line to indicate the line truncation.
    /// - Returns: The new line which is truncated if it overflows the `extent`.
    public func makeTruncatedLine(codeUnitRange: Range<Int>, extent: CGFloat,
                                  breakMode: BreakMode, truncationPlace: TruncationPlace,
                                  tokenLine: ComposedLine) -> ComposedLine {
        precondition(!codeUnitRange.isEmpty, "The range of a line is empty")

        return makeLine(TRTypesetterCreateTruncatedLine(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue,
            truncationPlace.coreValue,
            tokenLine.core
        ))
    }

    /// Creates a line of specified character range, truncating it if it overflows the specified extent.
    ///
    /// - Parameters:
    ///   - characterRange: The character range of the line in source string.
    ///   - extent: The extent at which truncation will begin.
    ///   - breakMode: The truncation mode to be used on the line.
    ///   - truncationPlace: The place of truncation for the line.
    ///   - tokenLine: The token line to indicate the line truncation.
    /// - Returns: The new line which is truncated if it overflows the `extent`.
    public func makeTruncatedLine(characterRange: Range<String.Index>, extent: CGFloat,
                                  breakMode: BreakMode, truncationPlace: TruncationPlace,
                                  tokenLine: ComposedLine) -> ComposedLine {
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)

        return makeTruncatedLine(codeUnitRange: codeUnitRange, extent: extent, breakMode: breakMode,
                                 truncationPlace: truncationPlace, tokenLine: tokenLine)
    }

    /// Creates a justified line of specified UTF-16 range.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range of the line in source string.
    ///   - justificationFactor: The factor that specifies the full or partial justification. When
    ///                          set to 1.0 or greater, full justification is performed. If this
    ///                          parameter is set to less than 1.0, varying degrees of partial
    ///                          justification are performed. If it is set to 0 or less, no
    ///                          justification is performed.
    ///   - justificationExtent: The extent at which the line should be justified. If it is less
    ///                          than the actual width of the line, then negative justification is
    ///                          performed (that is, words are squeezed together).
    /// - Returns: The new justified line.
    public func makeJustifiedLine(codeUnitRange: Range<Int>,
                                  justificationFactor: CGFloat,
                                  justificationExtent: CGFloat) -> ComposedLine {
        precondition(!codeUnitRange.isEmpty, "The range of a line is empty")

        return makeLine(TRTypesetterCreateJustifiedLine(
            core,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(justificationFactor),
            TRFloat(justificationExtent)
        ))
    }

    /// Creates a justified line of specified character range.
    ///
    /// - Parameters:
    ///   - characterRange: The character range of the line in source string.
    ///   - justificationFactor: The factor that specifies the full or partial justification. When
    ///                          set to 1.0 or greater, full justification is performed. If this
    ///                          parameter is set to less than 1.0, varying degrees of partial
    ///                          justification are performed. If it is set to 0 or less, no
    ///                          justification is performed.
    ///   - justificationExtent: The extent at which the line should be justified. If it is less
    ///                          than the actual width of the line, then negative justification is
    ///                          performed (that is, words are squeezed together).
    /// - Returns: The new justified line.
    public func makeJustifiedLine(characterRange: Range<String.Index>,
                                  justificationFactor: CGFloat,
                                  justificationExtent: CGFloat) -> ComposedLine {
        let codeUnitRange: Range<Int> = string.utf16Range(forCharacterRange: characterRange)

        return makeJustifiedLine(codeUnitRange: codeUnitRange,
                                 justificationFactor: justificationFactor,
                                 justificationExtent: justificationExtent)
    }

    // MARK: Editing

    /// Makes sure that the text can be edited in place: Core can edit it, and no other typesetter
    /// shares it. Otherwise it is copied.
    private mutating func makeEditable() {
        if !storage.isMutable || !isKnownUniquelyReferenced(&storage) {
            // Core cannot copy a text in a batch, and a copy that is made in one is not edited.
            precondition(!storage.isEditing, "A typesetter cannot be copied and edited in an editing batch.")

            storage = storage.makeMutableCopy()
        }
    }

    /// Begins a batch of edits, which Core handles together when `endEditing()` is called. No line
    /// can be made, and no copy can be edited, until it ends. The attributes can be set and removed in a batch, and each
    /// paragraph that they change is shaped once, at its end, so a text with many attributes is
    /// built in a batch. Batches do not nest.
    ///
    /// - Precondition: This typesetter is not in a batch already.
    public mutating func beginEditing() {
        // Core requires that the typesetter is not in a batch, and has no way to tell it.
        makeEditable()

        precondition(!storage.isEditing, "The typesetter is already in an editing batch.")

        TRTypesetterBeginEditing(storage.core)
        storage.isEditing = true
    }

    /// Ends a batch of edits.
    ///
    /// - Precondition: This typesetter is in a batch.
    public mutating func endEditing() {
        precondition(storage.isEditing, "The typesetter is not in an editing batch.")

        storage.isEditing = false
        TRTypesetterEndEditing(storage.core)
    }

    /// Starts the batch of an edit that changes several attributes, so that each paragraph that
    /// they touch is shaped once at the end, not after each attribute. Batches do not nest, so there
    /// is nothing to start, and nothing to end, if the caller is in a batch already. The text must
    /// be editable already.
    ///
    /// - Returns: Whether the batch was started, which `endGroup(_:)` needs.
    private func beginGroup() -> Bool {
        guard !storage.isEditing else {
            return false
        }

        TRTypesetterBeginEditing(storage.core)
        storage.isEditing = true

        return true
    }

    private func endGroup(_ isStarted: Bool) {
        if isStarted {
            storage.isEditing = false
            TRTypesetterEndEditing(storage.core)
        }
    }

    private func edited<Result>(_ result: Result) -> Result {
        storage.didEdit()

        return result
    }

    private func withUnits<Result>(_ string: String, _ body: (UnsafePointer<UInt16>?, TRUInteger) -> Result) -> Result {
        return Array(string.utf16).withUnsafeBufferPointer { (pointer) in
            body(pointer.baseAddress, TRUInteger(pointer.count))
        }
    }

    /// Appends the string to the end of this text.
    ///
    /// - Returns: `true` if the string was appended.
    @discardableResult
    public mutating func append(_ string: String) -> Bool {
        makeEditable()

        return edited(withUnits(string) { TRTypesetterAppendCodeUnits(storage.core, $0, $1) != 0 })
    }

    /// Inserts the string at an index of this text.
    ///
    /// - Returns: `true` if the string was inserted, `false` if the index is past the end.
    @discardableResult
    public mutating func insert(_ string: String, at index: Int) -> Bool {
        guard index >= 0 else {
            return false
        }

        makeEditable()

        return edited(withUnits(string) { TRTypesetterInsertCodeUnits(
            storage.core,
            TRUInteger(index),
            $0,
            $1
        ) != 0 })
    }

    /// Deletes a range of this text.
    ///
    /// - Returns: `true` if the range was deleted, `false` if it is not within the text.
    @discardableResult
    public mutating func delete(in range: Range<Int>) -> Bool {
        guard range.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(TRTypesetterDeleteCodeUnits(
            storage.core,
            TRUInteger(range.lowerBound),
            TRUInteger(range.count)
        ) != 0)
    }

    /// Replaces a range of this text with the string.
    ///
    /// - Returns: `true` if the range was replaced, `false` if it is not within the text.
    @discardableResult
    public mutating func replace(_ range: Range<Int>, with string: String) -> Bool {
        guard range.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(withUnits(string) {
            TRTypesetterReplaceCodeUnits(
                storage.core,
                TRUInteger(range.lowerBound),
                TRUInteger(range.count),
                $0,
                $1
            ) != 0
        })
    }

    /// Replaces the whole content of this text with the string, removing all of its attributes.
    ///
    /// - Returns: `true` if the content was replaced.
    @discardableResult
    public mutating func setString(_ string: String) -> Bool {
        makeEditable()

        return edited(withUnits(string) { TRTypesetterSetCodeUnits(storage.core, $0, $1) != 0 })
    }

    private func set(_ attribute: TRAttribute, in range: Range<Int>) -> Bool {
        var attribute = attribute

        return TRTypesetterSetAttribute(
            storage.core,
            TRUInteger(range.lowerBound),
            TRUInteger(range.count),
            &attribute
        ) != 0
    }

    private func number(_ value: Any) -> CGFloat? {
        return (value as? NSNumber).flatMap { CGFloat(exactly: $0) }
    }

    /// Sets an attribute on a range of this text. These keys are known: `.typeface`, `.typeSize`,
    /// `.scaleX`, `.scaleY`, `.baselineOffset`, `.obliqueness`, `.replacement`, `.foregroundColor`,
    /// `.backgroundColor`, `.underlineStyle`, `.strikethroughStyle`, `.underlineColor` and
    /// `.strikethroughColor` (which both set the color of the decorations), `.language`,
    /// `.fontFeatures` and `.paragraphStyle`. A zero underline or strikethrough style removes it.
    ///
    /// - Returns: `true` if the attribute was set, `false` if the key or the value is not known, or
    ///            the range is not within the text.
    @discardableResult
    public mutating func setAttribute(_ key: NSAttributedString.Key, value: Any, in range: Range<Int>) -> Bool {
        makeEditable()

        var attributes: [TRAttribute] = []
        var features: TRFontFeaturesRef?

        switch key {
        case .typeface:
            if let typeface = value as? Typeface {
                attributes.append(.typeface(typeface.core))
                storage.objects.typefaces[typeface.core] = typeface
            }
        case .typeSize:
            attributes = number(value).map { [.typeSize($0)] } ?? []
        case .scaleX:
            attributes = number(value).map { [.scaleX($0)] } ?? []
        case .scaleY:
            attributes = number(value).map { [.scaleY($0)] } ?? []
        case .baselineOffset:
            attributes = number(value).map { [.baselineOffset($0)] } ?? []
        case .obliqueness:
            attributes = number(value).map { [.obliqueness($0)] } ?? []
        case .replacement:
            if let replacement = value as? TextReplacement {
                let identifier = ObjectIdentifier(replacement)
                let core = storage.replacementCores[identifier] ?? replacement.makeCoreReplacement()

                if let core = core {
                    storage.replacementCores[identifier] = core
                    storage.objects.replacements[UnsafeRawPointer(core)] = replacement
                    attributes.append(.replacement(core))
                }
            }
        case .foregroundColor:
            attributes = (value as? UIColor).map { [.foregroundColor($0)] } ?? []
        case .backgroundColor:
            attributes = (value as? UIColor).map { [.backgroundColor($0)] } ?? []
        case .underlineStyle:
            if let style = number(value) {
                if style != 0 {
                    attributes.append(.underline())
                } else {
                    return removeAttribute(key, in: range)
                }
            }
        case .strikethroughStyle:
            if let style = number(value) {
                if style != 0 {
                    attributes.append(.strikethrough())
                } else {
                    return removeAttribute(key, in: range)
                }
            }
        case .underlineColor, .strikethroughColor:
            attributes = (value as? UIColor).map { [.decorationColor($0)] } ?? []
        case .language:
            attributes = (value as? String).map { [.language($0)] } ?? []
        case .fontFeatures:
            if let dictionary = value as? [SFNTTag: Int] {
                let items = dictionary.map { TROpenTypeFeature(
                    tag: $0.key.rawValue,
                    value: UInt32(clamping: max($0.value, 0))
                ) }

                features = TRFontFeaturesCreate(items, TRUInteger(items.count))
                attributes = features.map { [.fontFeatures($0)] } ?? []
            }
        case .paragraphStyle:
            if let style = value as? NSParagraphStyle {
                attributes = TRAttribute.attributes(of: style)
            }
        default:
            break
        }

        defer {
            // The text holds the font features now.
            features.map { TRFontFeaturesRelease($0) }
        }

        guard !attributes.isEmpty else {
            return false
        }

        // A paragraph style is many attributes in Core, and the ones that it leaves out are
        // removed, so they are changed in a batch. Any other key sets one attribute.
        let isStarted = key == .paragraphStyle && beginGroup()
        defer { endGroup(isStarted) }

        if key == .paragraphStyle && range.lowerBound >= 0 {
            // The fields that the style leaves out are zero, so the old ones must not stay.
            let kept = Set(attributes.map { Int($0.type) })

            for type in TRAttribute.paragraphTypes where !kept.contains(type) {
                TRTypesetterRemoveAttribute(
                    storage.core,
                    TRUInteger(range.lowerBound),
                    TRUInteger(range.count),
                    TRAttributeType(type)
                )
            }
        }

        return edited(attributes.reduce(true) { set($1, in: range) && $0 })
    }

    /// Sets the attributes that are known on a range of this text, as `setAttribute(_:value:in:)`
    /// does. The color of the decorations comes from `.underlineColor`, or else from
    /// `.strikethroughColor`.
    public mutating func setAttributes(_ attributes: [NSAttributedString.Key: Any], in range: Range<Int>) {
        guard !attributes.isEmpty else {
            return
        }

        makeEditable()

        // Each attribute that is set shapes the paragraph again, unless they are set in a batch.
        let isStarted = beginGroup()
        defer { endGroup(isStarted) }

        for (key, value) in attributes where key != .underlineColor {
            setAttribute(key, value: value, in: range)
        }

        if let color = attributes[.underlineColor] {
            setAttribute(.underlineColor, value: color, in: range)
        }
    }

    /// Removes an attribute from a range of this text.
    ///
    /// - Returns: `true` if the attribute was removed, `false` if the key is not known or the range
    ///            is not within the text.
    @discardableResult
    public mutating func removeAttribute(_ key: NSAttributedString.Key, in range: Range<Int>) -> Bool {
        let types: [Int]

        switch key {
        case .typeface:
            types = [Int(TRAttributeTypeface)]
        case .typeSize:
            types = [Int(TRAttributeTypeSize)]
        case .scaleX:
            types = [Int(TRAttributeScaleX)]
        case .scaleY:
            types = [Int(TRAttributeScaleY)]
        case .baselineOffset:
            types = [Int(TRAttributeBaselineOffset)]
        case .obliqueness:
            types = [Int(TRAttributeObliqueness)]
        case .replacement:
            types = [Int(TRAttributeReplacement)]
        case .foregroundColor:
            types = [Int(TRAttributeForegroundColor)]
        case .backgroundColor:
            types = [Int(TRAttributeBackgroundColor)]
        case .underlineStyle:
            types = [Int(TRAttributeUnderline)]
        case .strikethroughStyle:
            types = [Int(TRAttributeStrikethrough)]
        case .underlineColor, .strikethroughColor:
            types = [Int(TRAttributeDecorationColor)]
        case .language:
            types = [Int(TRAttributeLanguage)]
        case .fontFeatures:
            types = [Int(TRAttributeFontFeatures)]
        case .paragraphStyle:
            types = TRAttribute.paragraphTypes
        default:
            return false
        }

        guard range.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        // A paragraph style is many attributes in Core, which are removed in a batch.
        let isStarted = types.count > 1 && beginGroup()
        defer { endGroup(isStarted) }

        return edited(types.reduce(true) {
            TRTypesetterRemoveAttribute(
                storage.core,
                TRUInteger(range.lowerBound),
                TRUInteger(range.count),
                TRAttributeType($1)
            ) != 0 && $0
        })
    }
}

extension Typesetter: Equatable {
    /// Returns whether two typesetters have the same text, with the same attributes and the same
    /// default attributes.
    ///
    /// A typesetter and its copies are equal at once until one of them is edited. Otherwise the
    /// texts are compared, which takes time that is proportional to their lengths. The attributes
    /// are those that Core knows, as `attributes(at:)` returns them, so an attribute that it does
    /// not know does not count. Values that are not `Equatable`, such as the typeface or a text
    /// replacement, are equal if they are the same object.
    public static func == (lhs: Typesetter, rhs: Typesetter) -> Bool {
        if lhs.storage === rhs.storage {
            return true
        }

        return lhs.length == rhs.length
            && NSDictionary(dictionary: lhs.defaultAttributes).isEqual(to: rhs.defaultAttributes)
            && lhs.attributesString.isEqual(rhs.attributesString)
    }

    // The attributed string that is made of Core, not the one that the text was made from.
    private var attributesString: NSAttributedString {
        return storage.attributedStringCache.get { makeAttributedString() }
    }
}
