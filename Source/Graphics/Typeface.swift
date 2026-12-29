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

/// An ID of a glyph in a font.
public typealias GlyphID = UInt16

/// A tag that identifies a registered typeface. It is a positive integer, and zero means none.
public typealias TypefaceTag = Int

/// An ID of a family of typefaces. It is a positive integer, and zero means none.
public typealias TypeFamilyID = Int

/// The `Typeface` class specifies the typeface and intrinsic style of a font. This is used in the
/// renderer, along with optionally `Renderer` settings like `typeSize`, `obliqueness`, `scaleX`, to
/// specify how text appears when drawn (and measured).
///
/// A typeface is immutable and can be used from any thread.
///
/// The variation and color instances of a typeface tell the same axes, named styles, palettes and
/// bitmap strikes as it does, as those belong to the font. What a font does not have, such as the
/// axes of a font that is not variable, is `nil`, not an empty array.
// Unchecked because everything is set once in the initializers.
public final class Typeface: @unchecked Sendable {
    /// The typeface of Core that answers everything about the font.
    let trTypeface: TRTypefaceRef

    private struct Names {
        var family: String
        var style: String
        var full: String
    }

    private let names = Lazy<Names>()

    /// The properties that belong to the font, so a typeface and all of its variation and color
    /// instances share them. Each one is read from the typeface that is asked first, which tells
    /// the same as the others, and then kept.
    private final class SharedProperties: Sendable {
        let variationAxes = Lazy<[VariationAxis]?>()
        let namedStyles = Lazy<[NamedStyle]?>()
        let paletteEntryNames = Lazy<[String]?>()
        let predefinedPalettes = Lazy<[ColorPalette]?>()
        let bitmapStrikes = Lazy<[BitmapStrike]>()
    }

    private let shared: SharedProperties

    // What differs between the instances. An instance keeps the values that it was created with, as
    // they were given, and a typeface of a font file reads its own from Core. The one that an
    // instance does not change is the one of the typeface that it is derived from.
    private let instanceCoordinates: Lazy<[CGFloat]?>
    private let instanceColors: Lazy<[UIColor]?>

    /// Creates a typeface that retains the typeface of Core, so it can outlive its font file.
    init(retaining trTypeface: TRTypefaceRef) {
        self.trTypeface = TRTypefaceRetain(trTypeface)!
        self.shared = SharedProperties()
        self.instanceCoordinates = Lazy()
        self.instanceColors = Lazy()
    }

    /// Creates a typeface that takes over the reference of the typeface of Core, and shares the
    /// properties of the typeface that it is derived from.
    private init(
        owning trTypeface: TRTypefaceRef,
        sharing shared: SharedProperties,
        coordinates: Lazy<[CGFloat]?>,
        colors: Lazy<[UIColor]?>
    ) {
        self.trTypeface = trTypeface
        self.shared = shared
        self.instanceCoordinates = coordinates
        self.instanceColors = colors
    }

    deinit {
        TRTypefaceRelease(trTypeface)
    }

    // MARK: Variations

    /// A Boolean value that indicates whether the typeface supports OpenType font variations.
    public var isVariable: Bool {
        return TRTypefaceIsVariable(trTypeface) != 0
    }

    /// The variation axes of this typeface, or `nil` if it is not variable.
    public var variationAxes: [VariationAxis]? {
        return shared.variationAxes.get {
            let pointer = TRTypefaceGetVariationAxesPtr(trTypeface)
            let count = Int(TRTypefaceGetVariationAxisCount(trTypeface))

            guard count > 0 else {
                return nil
            }

            return (0 ..< count).map { VariationAxis(axis: pointer![$0]) }
        }
    }

    /// The named styles of this typeface, or `nil` if it is not variable or has none.
    public var namedStyles: [NamedStyle]? {
        return shared.namedStyles.get {
            let pointer = TRTypefaceGetNamedStylesPtr(trTypeface)
            let count = Int(TRTypefaceGetNamedStyleCount(trTypeface))

            guard TRTypefaceGetVariationAxisCount(trTypeface) > 0 && count > 0 else {
                return nil
            }

            return (0 ..< count).map { NamedStyle(style: pointer![$0]) }
        }
    }

    /// Returns a variation instance of this typeface with the specified design coordinates.
    ///
    /// A coordinate outside the range of its axis is limited to that range, while the
    /// `variationCoordinates` of the instance stay as they are given here.
    ///
    /// - Parameter coordinates: The variation design coordinates, one for each variation axis.
    /// - Returns: A variation instance of this typeface with the specified design coordinates, or
    ///            `nil` if this typeface is not variable.
    public func variationInstance(forCoordinates coordinates: [CGFloat]) -> Typeface? {
        guard isVariable else {
            return nil
        }

        precondition(
            coordinates.count == Int(TRTypefaceGetVariationAxisCount(trTypeface)),
            "The number of coordinates does not match the number of variation axes"
        )

        let floats = coordinates.map { TRFloat($0) }
        guard let trInstance = TRTypefaceCreateWithVariation(
            trTypeface,
            floats,
            TRUInteger(floats.count)
        ) else {
            return nil
        }

        return Typeface(
            owning: trInstance,
            sharing: shared,
            coordinates: Lazy<[CGFloat]?>(value: coordinates),
            colors: instanceColors
        )
    }

    /// The design variation coordinates of this typeface, or `nil` if it is not variable. A
    /// variation instance tells the ones that it was created with, as they were given.
    public var variationCoordinates: [CGFloat]? {
        return instanceCoordinates.get {
            let pointer = TRTypefaceGetVariationCoordinatesPtr(trTypeface)
            let count = Int(TRTypefaceGetVariationAxisCount(trTypeface))

            guard count > 0 else {
                return nil
            }

            return (0 ..< count).map { CGFloat(pointer![$0]) }
        }
    }

    // MARK: Colors

    /// The names of the palette entries of this typeface, or `nil` if it has no color palettes.
    public var paletteEntryNames: [String]? {
        return shared.paletteEntryNames.get {
            let pointer = TRTypefaceGetPaletteEntriesPtr(trTypeface)
            let count = Int(TRTypefaceGetPaletteEntryCount(trTypeface))

            guard count > 0 else {
                return nil
            }

            return (0 ..< count).map { String(pointer![$0].name) }
        }
    }

    /// The predefined color palettes of this typeface, or `nil` if it has no color palettes.
    public var predefinedPalettes: [ColorPalette]? {
        return shared.predefinedPalettes.get {
            let pointer = TRTypefaceGetPredefinedPalettesPtr(trTypeface)
            let count = Int(TRTypefaceGetPredefinedPaletteCount(trTypeface))

            guard TRTypefaceGetPaletteEntryCount(trTypeface) > 0 && count > 0 else {
                return nil
            }

            return (0 ..< count).map { ColorPalette(palette: pointer![$0]) }
        }
    }

    /// The colors associated with this typeface, or `nil` if it has no color palettes. A color
    /// instance tells the ones that it was created with, as they were given.
    public var associatedColors: [UIColor]? {
        return instanceColors.get {
            let pointer = TRTypefaceGetAssociatedColorsPtr(trTypeface)
            let count = Int(TRTypefaceGetPaletteEntryCount(trTypeface))

            guard count > 0 else {
                return nil
            }

            return (0 ..< count).map { UIColor(coreValue: pointer![$0]) }
        }
    }

    /// Returns a color instance of this typeface with the specified colors array.
    ///
    /// The instance tells the colors as they are given here, so they can be compared with what was
    /// passed.
    ///
    /// - Parameter colors: The colors array, one for each palette entry.
    /// - Returns: A color instance of this typeface with the specified colors array, or `nil` if
    ///            this typeface has no color palettes.
    public func colorInstance(forColors colors: [UIColor]) -> Typeface? {
        let entryCount = Int(TRTypefaceGetPaletteEntryCount(trTypeface))
        guard entryCount > 0 else {
            return nil
        }

        precondition(
            colors.count == entryCount,
            "The number of colors does not match the number of palette entries"
        )

        let values = colors.map { $0.coreValue }
        guard let trInstance = TRTypefaceCreateWithColors(
            trTypeface,
            values,
            TRUInteger(values.count)
        ) else {
            return nil
        }

        return Typeface(
            owning: trInstance,
            sharing: shared,
            coordinates: instanceCoordinates,
            colors: Lazy<[UIColor]?>(value: colors)
        )
    }

    // MARK: Description

    private var lazyNames: Names {
        return names.get {
            Names(
                family: String(TRTypefaceGetFamilyName(trTypeface)),
                style: String(TRTypefaceGetStyleName(trTypeface)),
                full: String(TRTypefaceGetFullName(trTypeface))
            )
        }
    }

    /// The family name of this typeface.
    public var familyName: String {
        return lazyNames.family
    }

    /// The style name of this typeface.
    public var styleName: String {
        return lazyNames.style
    }

    /// The full name of this typeface.
    public var fullName: String {
        return lazyNames.full
    }

    /// The typographic weight of this typeface. The weight value determines the thickness
    /// associated with a given character in a typeface.
    public var weight: Weight {
        return Weight(coreValue: TRTypefaceGetWeight(trTypeface))
    }

    /// The typographic width of this typeface. The width value determines whether a typeface is
    /// expanded or condensed when it is displayed.
    public var width: Width {
        return Width(coreValue: TRTypefaceGetWidth(trTypeface))
    }

    /// The typographic slope of this typeface. The slope value determines whether a typeface is
    /// plain or slanted when it is displayed.
    public var slope: Slope {
        return Slope(coreValue: TRTypefaceGetSlope(trTypeface))
    }

    // MARK: Metrics

    /// The number of font units per EM square for this typeface.
    public var unitsPerEm: Int {
        return Int(TRTypefaceGetUnitsPerEM(trTypeface))
    }

    /// The typographic ascender of this typeface expressed in font units.
    public var ascent: Int {
        return Int(TRTypefaceGetAscent(trTypeface))
    }

    /// The typographic descender of this typeface expressed in font units.
    public var descent: Int {
        return Int(TRTypefaceGetDescent(trTypeface))
    }

    /// The typographic leading of this typeface expressed in font units.
    public var leading: Int {
        return Int(TRTypefaceGetLeading(trTypeface))
    }

    /// The number of glyphs in this typeface.
    public var glyphCount: Int {
        return Int(TRTypefaceGetGlyphCount(trTypeface))
    }

    /// The font bounding box expressed in font units. The box is large enough to contain any glyph
    /// from the font.
    public var boundingBox: CGRect {
        return CGRect(TRTypefaceGetBoundingBox(trTypeface))
    }

    /// The position, in font units, of the underline for this typeface.
    public var underlinePosition: Int {
        return Int(TRTypefaceGetUnderlinePosition(trTypeface))
    }

    /// The thickness, in font units, of the underline for this typeface.
    public var underlineThickness: Int {
        return Int(TRTypefaceGetUnderlineThickness(trTypeface))
    }

    /// The position, in font units, of the strikeout for this typeface.
    public var strikeoutPosition: Int {
        return Int(TRTypefaceGetStrikeoutPosition(trTypeface))
    }

    /// The thickness, in font units, of the strikeout for this typeface.
    public var strikeoutThickness: Int {
        return Int(TRTypefaceGetStrikeoutThickness(trTypeface))
    }

    /// A Boolean value that indicates whether the glyphs of this typeface have outlines. The glyphs
    /// of a typeface that is not scalable, such as a color emoji font with bitmaps only, have
    /// images at the sizes of its bitmap strikes.
    public var isScalable: Bool {
        return TRTypefaceIsScalable(trTypeface) != 0
    }

    /// The sizes at which this typeface has the images of its glyphs, which is empty for a typeface
    /// that has none.
    public var bitmapStrikes: [BitmapStrike] {
        return shared.bitmapStrikes.get {
            let pointer = TRTypefaceGetBitmapStrikesPtr(trTypeface)
            let count = Int(TRTypefaceGetBitmapStrikeCount(trTypeface))

            return (0 ..< count).map {
                BitmapStrike(
                    pixelWidth: CGFloat(pointer![$0].pixelWidth),
                    pixelHeight: CGFloat(pointer![$0].pixelHeight)
                )
            }
        }
    }

    // MARK: Tables

    /// Returns the size of the table specified by the tag, without reading it.
    ///
    /// - Parameter tag: The tag of the table.
    /// - Returns: The size of the table in bytes, which is zero if no such table exists.
    public func sizeOfTable(_ tag: SFNTTag) -> Int {
        return Int(TRTypefaceGetTableSize(trTypeface, tag.rawValue))
    }

    /// Returns the data of the table specified by the tag.
    ///
    /// - Parameter tag: The tag of the table.
    /// - Returns: The data of the intended table, or `nil` if no such table exists.
    public func dataOfTable(_ tag: SFNTTag) -> Data? {
        return dataOfTable(tag, offset: 0, length: sizeOfTable(tag))
    }

    /// Returns a part of the data of the table specified by the tag. Only the part that is asked
    /// for is read from the font, so a part of a big table is cheap.
    ///
    /// - Parameters:
    ///   - tag: The tag of the table.
    ///   - offset: The offset in the table from where to copy, in bytes.
    ///   - length: The maximum number of bytes to copy. A part that goes beyond the end of the
    ///             table is cut short.
    /// - Returns: The data copied from the table, or `nil` if no such table exists or the offset is
    ///            not within it.
    public func dataOfTable(_ tag: SFNTTag, offset: Int, length: Int) -> Data? {
        precondition(offset >= 0 && length >= 0, .indexOutOfRange)

        guard length > 0 else {
            return nil
        }

        var data = Data(count: length)
        let copied = data.withUnsafeMutableBytes { (bytes) in
            Int(TRTypefaceGetTableData(
                trTypeface,
                tag.rawValue,
                TRUInteger(offset),
                bytes.baseAddress,
                TRUInteger(length)
            ))
        }

        guard copied > 0 else {
            return nil
        }

        data.removeSubrange(copied...)
        return data
    }

    // MARK: Glyphs

    /// Returns the glyph id for the specified code point.
    ///
    /// - Parameter codePoint: The code point for which the glyph id is obtained.
    /// - Returns: The glyph id for the specified code point.
    public func glyphID(forCodePoint codePoint: UTF32Char) -> GlyphID {
        return TRTypefaceGetGlyphID(trTypeface, codePoint)
    }

    /// Returns the glyph id for the specified code point followed by a variation selector.
    ///
    /// - Parameters:
    ///   - codePoint: The code point for which the glyph id is obtained.
    ///   - selector: The variation selector that follows the code point.
    /// - Returns: The glyph id of the variant, or zero if the typeface has no such variant.
    public func variantGlyphID(forCodePoint codePoint: UTF32Char, selector: UTF32Char) -> GlyphID {
        return TRTypefaceGetVariantGlyphID(trTypeface, codePoint, selector)
    }

    /// Returns the name that the font gives to a glyph in its post table, or its charset if it is
    /// a CFF font.
    ///
    /// - Parameter glyphID: The id of the glyph.
    /// - Returns: The name of the glyph, or `nil` if the font has none for it.
    public func glyphName(forGlyph glyphID: GlyphID) -> String? {
        var buffer = [CChar](repeating: 0, count: 256)
        let length = Int(TRTypefaceGetGlyphName(
            trTypeface,
            glyphID,
            &buffer,
            TRUInteger(buffer.count)
        ))

        return length > 0 ? String(coreCharacters: buffer, length: length) : nil
    }

    /// Retrieves the advance for the specified glyph.
    ///
    /// - Parameters:
    ///   - glyphID: The glyph id for which to retrieve the advance.
    ///   - typeSize: The size for which the advance is retrieved.
    ///   - vertical: The flag which indicates the type of advance, either horizontal or vertical.
    /// - Returns: The advance for the specified glyph.
    public func advance(forGlyph glyphID: GlyphID, typeSize: CGFloat, vertical: Bool) -> CGFloat {
        return CGFloat(TRTypefaceGetGlyphAdvance(
            trTypeface,
            glyphID,
            TRFloat(typeSize),
            vertical ? 1 : 0
        ))
    }

    /// Generates the path for the specified glyph.
    ///
    /// - Parameters:
    ///   - glyphID: The glyph id for which the path is generated.
    ///   - typeSize: The size for which the glyph path is required.
    ///   - transform: The transform applied to the path. Can be `nil` if no transformation is
    ///                required.
    /// - Returns: The path for the specified glyph.
    public func path(forGlyph glyphID: GlyphID, typeSize: CGFloat, transform: CGAffineTransform?) -> CGPath? {
        guard let trPath = TRTypefaceCreateGlyphPath(trTypeface, glyphID, TRFloat(typeSize)) else {
            return nil
        }
        defer { TRPathRelease(trPath) }

        // The path of Core points downward. The transform is meant for the upward path, so it
        // is applied between two flips.
        var matrix = CGAffineTransform.identity.coreValue
        if let transform = transform {
            let flip = CGAffineTransform(scaleX: 1.0, y: -1.0)

            matrix = flip.concatenating(transform).concatenating(flip).coreValue
        }

        return CGPath.make(from: trPath, transform: &matrix)
    }
}
