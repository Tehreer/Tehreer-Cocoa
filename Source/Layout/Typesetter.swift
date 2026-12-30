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

/// The `Typesetter` structure represents a text: UTF-16 code units along with the attributes of
/// their ranges, such as typeface, type size, colors, decorations, language and font features. A
/// typesetter lays out its text.
///
/// A typesetter is a value. A copy of it is independent: editing one never changes another.
/// Declare it with `var` to edit it. Copies can be used and edited from different threads, but
/// one variable cannot, as with an `Array`: it must not be changed while another thread reads or
/// changes it.
public struct Typesetter: @unchecked Sendable {
    final class Storage: @unchecked Sendable {
        let trTypesetter: TRTypesetterRef

        /// Whether Core can edit the text.
        let isMutable: Bool

        var objects: CoreTextObjects

        var isEditing = false

        private(set) var stringCache = Lazy<String>()
        private(set) var attributedStringCache = Lazy<NSAttributedString>()

        /// Takes over the reference of the typesetter of Core.
        init(trTypesetter: TRTypesetterRef, isMutable: Bool, objects: CoreTextObjects) {
            self.trTypesetter = trTypesetter
            self.isMutable = isMutable
            self.objects = objects
        }

        deinit {
            TRTypesetterRelease(trTypesetter)
        }

        func makeMutableCopy() -> Storage {
            return Storage(
                trTypesetter: TRTypesetterCreateMutableCopy(trTypesetter)!,
                isMutable: true,
                objects: objects
            )
        }

        /// Clears the caches after an edit.
        func didEdit() {
            stringCache = Lazy()
            attributedStringCache = Lazy()
        }
    }

    // The storage is only edited while it is not shared, see `makeEditable()`.
    var storage: Storage

    /// The default attributes that fill in what the text does not set. Only `.typeface`,
    /// `.typeSize`, `.scaleX`, `.scaleY`, `.baselineOffset` and `.obliqueness` are looked at.
    public let defaultAttributes: [Attribute]

    init(storage: Storage, defaultAttributes: [Attribute]) {
        self.storage = storage
        self.defaultAttributes = defaultAttributes
    }

    var trTypesetter: TRTypesetterRef {
        return storage.trTypesetter
    }

    var objects: CoreTextObjects {
        return storage.objects
    }

    /// Creates a typesetter of an empty text, which can be edited.
    ///
    /// - Parameter defaultAttributes: The attributes that apply where the text does not set its own.
    ///                                A text replacement is not used as a default.
    public init(defaultAttributes: [Attribute] = []) {
        _ = TRCustomAttributeInfo.registerAttributes

        var objects = CoreTextObjects()
        let defaults = TRAttribute.defaults(from: defaultAttributes, objects: &objects)
        let trTypesetter = withExtendedLifetime(defaults) {
            TRTypesetterCreateMutable(
                TRStringEncoding(TRStringEncodingUTF16),
                defaults.map { $0.value },
                TRUInteger(defaults.count)
            )
        }

        self.init(
            storage: Storage(trTypesetter: trTypesetter!, isMutable: true, objects: objects),
            defaultAttributes: defaultAttributes
        )
    }

    /// Creates a typesetter of the string, which has no attributes.
    ///
    /// - Parameters:
    ///   - string: The string of the text.
    ///   - defaultAttributes: The attributes that apply where the text does not set its own. A text
    ///                        replacement is not used as a default.
    public init(string: String, defaultAttributes: [Attribute] = []) {
        _ = TRCustomAttributeInfo.registerAttributes

        var objects = CoreTextObjects()
        let defaults = TRAttribute.defaults(from: defaultAttributes, objects: &objects)
        let units = Array(string.utf16)
        let trTypesetter = withExtendedLifetime(defaults) {
            units.withUnsafeBufferPointer { (pointer) in
                TRTypesetterCreate(
                    pointer.baseAddress,
                    TRUInteger(pointer.count),
                    TRStringEncoding(TRStringEncodingUTF16),
                    defaults.map { $0.value },
                    TRUInteger(defaults.count)
                )
            }
        }

        self.init(
            storage: Storage(trTypesetter: trTypesetter!, isMutable: false, objects: objects),
            defaultAttributes: defaultAttributes
        )
    }

    /// Creates a typesetter of the attributed string. This is a convenience that converts it: each
    /// key of `NSAttributedString.Key` that stands for an `Attribute`, and `.paragraphStyle`, is
    /// set on its range. The other keys, and the settings of a paragraph style that no `Attribute`
    /// stands for, such as its line break mode, are not kept.
    ///
    /// - Parameters:
    ///   - text: The text that needs to be typeset.
    ///   - defaultAttributes: The attributes that apply where the text does not set its own. A text
    ///                        replacement is not used as a default.
    public init(text attributedString: NSAttributedString, defaultAttributes: [Attribute] = []) {
        var editable = Typesetter(defaultAttributes: defaultAttributes)

        // A change of an attribute shapes its paragraph again unless it is made in a batch, which
        // shapes each paragraph once, at the end.
        editable.beginEditing()
        editable.append(attributedString.string)

        attributedString.enumerateAttributes(
            in: NSRange(location: 0, length: attributedString.length),
            options: []
        ) { (attributes, range, _) in
            let range = range.location ..< NSMaxRange(range)

            var list = Attribute.list(from: attributes)

            if let style = attributes[.paragraphStyle] as? NSParagraphStyle {
                list += Attribute.list(of: style)
            }

            editable.setAttributes(list, inCodeUnitRange: range)
        }

        editable.endEditing()

        let storage = Storage(
            trTypesetter: TRTypesetterCreateCopy(editable.trTypesetter)!,
            isMutable: false,
            objects: editable.objects
        )

        self.init(storage: storage, defaultAttributes: defaultAttributes)
    }

    /// The number of UTF-16 code units in this text.
    public var length: Int {
        return Int(TRTypesetterGetLength(trTypesetter))
    }

    /// The string of this text.
    public var string: String {
        return storage.stringCache.get { string(inCodeUnitRange: 0 ..< length) ?? "" }
    }

    /// Returns the string of a range of this text.
    ///
    /// - Parameter codeUnitRange: The UTF-16 range in this text.
    /// - Returns: The string of the range, or `nil` if the range is not within the text.
    public func string(inCodeUnitRange codeUnitRange: Range<Int>) -> String? {
        guard codeUnitRange.lowerBound >= 0 && codeUnitRange.upperBound <= length else {
            return nil
        }

        var units = [UInt16](repeating: 0, count: codeUnitRange.count)
        let isCopied = TRTypesetterGetCodeUnits(
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            &units
        )

        return isCopied != 0 ? String(decoding: units, as: UTF16.self) : nil
    }

    /// A conversion of this text to an attributed string, for the APIs that take one, with
    /// `.paragraphStyle` and the keys of `NSAttributedString.Key` that stand for an `Attribute`.
    ///
    /// It does not carry everything: the language, the number of first indent lines and the
    /// default attributes are left out, and an underline or strikethrough is a single line. Read
    /// `attributes(forCodeUnitAt:)` and `defaultAttributes` for the attributes of the text itself.
    public var attributedString: NSAttributedString {
        return storage.attributedStringCache.get { makeAttributedString() }
    }

    /// Returns the attributes at an index, and how many code units they apply to.
    ///
    /// - Parameter index: The index of a UTF-16 code unit.
    /// - Returns: The attributes that the code unit has, along with the length of the run, starting
    ///            at the index, over which they stay the same. It is `nil` if the index is not
    ///            within the text.
    public func attributes(forCodeUnitAt index: Int) -> (attributes: [Attribute], length: Int)? {
        guard index >= 0 else {
            return nil
        }

        var length: TRUInteger = 0
        guard let list = TRTypesetterCopyAttributes(trTypesetter, TRUInteger(index), &length) else {
            return nil
        }
        defer { TRAttributeListRelease(list) }

        var attributes: [Attribute] = []

        for itemIndex in 0 ..< TRAttributeListGetCount(list) {
            if let item = TRAttributeListGetItem(list, itemIndex),
               let attribute = makeAttribute(of: item.pointee) {
                attributes.append(attribute)
            }
        }

        return (attributes, Int(length))
    }

    /// Returns one attribute at an index.
    ///
    /// - Parameters:
    ///   - name: The attribute to look for.
    ///   - index: The index of a UTF-16 code unit.
    /// - Returns: The attribute with its value, or `nil` if the code unit does not have it.
    public func attribute(_ name: Attribute.Name, forCodeUnitAt index: Int) -> Attribute? {
        return attributes(forCodeUnitAt: index)?.attributes.first { $0.name == name }
    }

    private func makeAttribute(of item: TRAttribute) -> Attribute? {
        let value = item.value

        switch Int(item.type) {
        case Int(TRAttributeTypeface):
            return .typeface(objects.typefaces[value.typeface] ?? Typeface(retaining: value.typeface))
        case Int(TRAttributeTypeSize):
            return .typeSize(CGFloat(value.typeSize))
        case Int(TRAttributeScaleX):
            return .scaleX(CGFloat(value.scaleX))
        case Int(TRAttributeScaleY):
            return .scaleY(CGFloat(value.scaleY))
        case Int(TRAttributeBaselineOffset):
            return .baselineOffset(CGFloat(value.baselineOffset))
        case Int(TRAttributeObliqueness):
            return .obliqueness(CGFloat(value.obliqueness))
        case Int(TRAttributeReplacement):
            return objects.replacements[UnsafeRawPointer(value.replacement)].map { .replacement($0) }
        case Int(TRAttributeForegroundColor):
            return .foregroundColor(UIColor(coreValue: value.foregroundColor))
        case Int(TRAttributeBackgroundColor):
            return .backgroundColor(UIColor(coreValue: value.backgroundColor))
        case Int(TRAttributeUnderline):
            return .underline(value.underline != 0)
        case Int(TRAttributeStrikethrough):
            return .strikethrough(value.strikethrough != 0)
        case Int(TRAttributeDecorationColor):
            return .decorationColor(UIColor(coreValue: value.decorationColor))
        case Int(TRAttributeLanguage):
            return SFNTTag(rawValue: value.language).map { .language($0) }
        case Int(TRAttributeFontFeatures):
            return .fontFeatures(Typesetter.makeFeatures(of: value.fontFeatures))
        case TRCustomAttributeInfo.linkType:
            return .link(Unmanaged<NSURL>.fromOpaque(value.custom!).takeUnretainedValue() as URL)
        case Int(TRAttributeTextAlignment):
            return .textAlignment(TextAlignment(coreValue: value.textAlignment))
        case Int(TRAttributeFirstLineHeadIndent):
            return .firstLineHeadIndent(CGFloat(value.firstLineHeadIndent))
        case Int(TRAttributeHeadIndent):
            return .headIndent(CGFloat(value.headIndent))
        case Int(TRAttributeTailIndent):
            return .tailIndent(CGFloat(value.tailIndent))
        case Int(TRAttributeFirstIndentLineCount):
            return .firstIndentLineCount(Int(value.firstIndentLineCount))
        case Int(TRAttributeParagraphSpacingBefore):
            return .paragraphSpacingBefore(CGFloat(value.paragraphSpacingBefore))
        case Int(TRAttributeParagraphSpacing):
            return .paragraphSpacing(CGFloat(value.paragraphSpacing))
        case Int(TRAttributeLineHeightMultiple):
            return .lineHeightMultiple(CGFloat(value.lineHeightMultiple))
        case Int(TRAttributeMinimumLineHeight):
            return .minimumLineHeight(CGFloat(value.minimumLineHeight))
        case Int(TRAttributeMaximumLineHeight):
            return .maximumLineHeight(CGFloat(value.maximumLineHeight))
        case Int(TRAttributeLineSpacing):
            return .lineSpacing(CGFloat(value.lineSpacing))
        default:
            return nil
        }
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
        fromCodeUnitIndex index: Int,
        type: BoundaryType,
        direction: BoundaryDirection
    ) -> Int? {
        guard index >= 0 else {
            return nil
        }

        let boundary = TRTypesetterFindBoundary(
            trTypesetter,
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
    /// - Returns: The UTF-16 range of the segment, or `nil` if the index is past the end of the
    ///            text.
    public func boundaryRange(forCodeUnitAt index: Int, type: BoundaryType) -> Range<Int>? {
        guard index >= 0 else {
            return nil
        }

        let range = TRTypesetterGetBoundaryRange(trTypesetter, TRUInteger(index), type.coreValue)

        return range.index != TRUInteger.max
            ? Int(range.index) ..< Int(range.index + range.length)
            : nil
    }

    private func makeAttributedString() -> NSAttributedString {
        let result = NSMutableAttributedString(string: string)
        var index = 0

        while index < length, let run = attributes(forCodeUnitAt: index), run.length > 0 {
            result.addAttributes(
                Attribute.dictionary(from: run.attributes),
                range: NSRange(location: index, length: run.length)
            )
            index += run.length
        }

        return result
    }

    private static func makeFeatures(of trFontFeatures: TRFontFeaturesRef?) -> [SFNTTag: Int] {
        guard let trFontFeatures = trFontFeatures,
              let items = TRFontFeaturesGetItemsPtr(trFontFeatures) else {
            return [:]
        }

        var result: [SFNTTag: Int] = [:]
        for item in UnsafeBufferPointer(
            start: items,
            count: Int(TRFontFeaturesGetCount(trFontFeatures))
        ) {
            result[SFNTTag(rawValue: item.tag)!] = Int(item.value)
        }

        return result
    }

    private func makeLine(_ trComposedLine: TRComposedLineRef?) -> ComposedLine {
        guard let trComposedLine = trComposedLine else {
            fatalError("Could not make the line")
        }

        return ComposedLine(trComposedLine: trComposedLine, string: string, objects: objects)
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
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue
        ))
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
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue
        ))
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
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(layoutWidth)
        ))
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
                    trTypesetter,
                    TRUInteger(codeUnitRange.lowerBound),
                    TRUInteger(codeUnitRange.count),
                    truncationPlace.coreValue,
                    pointer.baseAddress,
                    TRUInteger(pointer.count),
                    TRStringEncoding(TRStringEncodingUTF16)
                )
            }
        } ?? TRTypesetterCreateTruncationToken(
            trTypesetter,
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
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(extent),
            breakMode.coreValue,
            truncationPlace.coreValue,
            tokenLine.trComposedLine
        ))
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
            trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRFloat(justificationFactor),
            TRFloat(justificationExtent)
        ))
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

    /// Begins a batch of edits, which take effect together when `endEditing()` is called. No line
    /// can be made, and no copy can be edited, until it ends. Attributes can be set and removed in
    /// a batch, which is faster than changing many of them one by one. Batches do not nest.
    ///
    /// - Precondition: This typesetter is not in a batch already.
    public mutating func beginEditing() {
        // Core requires that the typesetter is not in a batch, and has no way to tell it.
        makeEditable()

        precondition(!storage.isEditing, "The typesetter is already in an editing batch.")

        TRTypesetterBeginEditing(storage.trTypesetter)
        storage.isEditing = true
    }

    /// Ends a batch of edits.
    ///
    /// - Precondition: This typesetter is in a batch.
    public mutating func endEditing() {
        precondition(storage.isEditing, "The typesetter is not in an editing batch.")

        storage.isEditing = false
        TRTypesetterEndEditing(storage.trTypesetter)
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

        TRTypesetterBeginEditing(storage.trTypesetter)
        storage.isEditing = true

        return true
    }

    private func endGroup(_ isStarted: Bool) {
        if isStarted {
            storage.isEditing = false
            TRTypesetterEndEditing(storage.trTypesetter)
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

        return edited(withUnits(string) {
            TRTypesetterAppendCodeUnits(storage.trTypesetter, $0, $1) != 0
        })
    }

    /// Inserts the string at an index of this text.
    ///
    /// - Parameters:
    ///   - string: The string to insert.
    ///   - index: The UTF-16 index to insert at, which may be the length of the text.
    /// - Returns: `true` if the string was inserted, `false` if the index is past the end.
    @discardableResult
    public mutating func insert(_ string: String, atCodeUnitIndex index: Int) -> Bool {
        guard index >= 0 else {
            return false
        }

        makeEditable()

        return edited(withUnits(string) { TRTypesetterInsertCodeUnits(
            storage.trTypesetter,
            TRUInteger(index),
            $0,
            $1
        ) != 0 })
    }

    /// Deletes a range of this text.
    ///
    /// - Parameter codeUnitRange: The UTF-16 range in this text.
    /// - Returns: `true` if the range was deleted, `false` if it is not within the text.
    @discardableResult
    public mutating func delete(inCodeUnitRange codeUnitRange: Range<Int>) -> Bool {
        guard codeUnitRange.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(TRTypesetterDeleteCodeUnits(
            storage.trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count)
        ) != 0)
    }

    /// Replaces a range of this text with the string.
    ///
    /// - Parameters:
    ///   - codeUnitRange: The UTF-16 range in this text.
    ///   - string: The string to put in its place.
    /// - Returns: `true` if the range was replaced, `false` if it is not within the text.
    @discardableResult
    public mutating func replace(codeUnitRange: Range<Int>, with string: String) -> Bool {
        guard codeUnitRange.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(withUnits(string) {
            TRTypesetterReplaceCodeUnits(
                storage.trTypesetter,
                TRUInteger(codeUnitRange.lowerBound),
                TRUInteger(codeUnitRange.count),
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

        return edited(withUnits(string) {
            TRTypesetterSetCodeUnits(storage.trTypesetter, $0, $1) != 0
        })
    }

    private func setCore(_ attribute: TRAttribute, in range: Range<Int>) -> Bool {
        var attribute = attribute

        return TRTypesetterSetAttribute(
            storage.trTypesetter,
            TRUInteger(range.lowerBound),
            TRUInteger(range.count),
            &attribute
        ) != 0
    }

    // Gives an attribute to Core, keeping the object that it stands for.
    private func set(_ attribute: Attribute, in range: Range<Int>) -> Bool {
        guard let converted = TRAttribute.make(attribute, objects: &storage.objects) else {
            return false
        }

        return withExtendedLifetime(converted.owner) {
            setCore(converted.value, in: range)
        }
    }

    /// Sets an attribute on a range of this text. A paragraph attribute applies to the whole
    /// paragraphs that the range touches.
    ///
    /// - Parameters:
    ///   - attribute: The attribute to set.
    ///   - codeUnitRange: The UTF-16 range in this text.
    /// - Returns: `true` if the attribute was set, `false` if the range is not within the text.
    @discardableResult
    public mutating func setAttribute(
        _ attribute: Attribute,
        inCodeUnitRange codeUnitRange: Range<Int>
    ) -> Bool {
        guard codeUnitRange.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(set(attribute, in: codeUnitRange))
    }

    /// Sets the attributes on a range of this text, as `setAttribute(_:inCodeUnitRange:)` does.
    ///
    /// - Parameters:
    ///   - attributes: The attributes to set.
    ///   - codeUnitRange: The UTF-16 range in this text.
    public mutating func setAttributes(
        _ attributes: [Attribute],
        inCodeUnitRange codeUnitRange: Range<Int>
    ) {
        guard !attributes.isEmpty else {
            return
        }

        makeEditable()

        // Each attribute that is set shapes the paragraph again, unless they are set in a batch.
        let isStarted = beginGroup()
        defer { endGroup(isStarted) }

        for attribute in attributes {
            setAttribute(attribute, inCodeUnitRange: codeUnitRange)
        }
    }

    /// Removes an attribute from a range of this text. A paragraph attribute is only removed from
    /// the paragraphs that lie wholly within the range.
    ///
    /// - Parameters:
    ///   - name: The attribute to remove.
    ///   - codeUnitRange: The UTF-16 range in this text.
    /// - Returns: `true` if the attribute was removed, `false` if the range is not within the text.
    @discardableResult
    public mutating func removeAttribute(
        _ name: Attribute.Name,
        inCodeUnitRange codeUnitRange: Range<Int>
    ) -> Bool {
        guard codeUnitRange.lowerBound >= 0 else {
            return false
        }

        makeEditable()

        return edited(TRTypesetterRemoveAttribute(
            storage.trTypesetter,
            TRUInteger(codeUnitRange.lowerBound),
            TRUInteger(codeUnitRange.count),
            TRAttributeType(name.coreType)
        ) != 0)
    }
}

extension Typesetter: Equatable {
    /// Returns whether two typesetters have the same text, with the same attributes and the same
    /// default attributes.
    ///
    /// The typeface and a text replacement are equal if they are the same object.
    public static func == (lhs: Typesetter, rhs: Typesetter) -> Bool {
        return lhs.storage === rhs.storage
            || TRTypesetterIsEqual(lhs.trTypesetter, rhs.trTypesetter) != 0
    }
}
