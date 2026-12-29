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


import Testing
import UIKit
@testable import TehreerCocoa

/// Tests of the font files and the typefaces that they create, which come from Tehreer Core. The
/// fonts are the small ones that Core uses for its own tests.
struct FontFileTests {
    private func fontPath(_ name: String) -> String {
        return TestFonts.path(name)
    }

    @Test func `static font`() throws {
        // Given
        let path = fontPath("Roboto-Regular.abc.ttf")

        // When
        let fontFile = try #require(FontFile(path: path))
        let typeface = try #require(fontFile.typefaces.first)

        // Then
        #expect(fontFile.typefaces.count == 1)

        #expect(!typeface.isVariable)
        #expect(typeface.familyName == "Roboto")
        #expect(typeface.styleName == "Regular")
        #expect(typeface.fullName == "Roboto Regular")
        #expect(typeface.weight == .regular)
        #expect(typeface.unitsPerEm == 2048)
        #expect(typeface.ascent == 1900)
        #expect(typeface.descent == 500)

        #expect(typeface.glyphID(forCodePoint: 0x61) == 1)
        #expect(typeface.glyphID(forCodePoint: 0x7A) == 0)
        #expect(typeface.advance(forGlyph: 1, typeSize: 2048.0, vertical: false) == 1114.0)
        #expect(typeface.path(forGlyph: 1, typeSize: 2048.0, transform: nil) != nil)
    }

    @Test func `font from data`() throws {
        // Given
        let data = try Data(contentsOf: URL(fileURLWithPath: fontPath("Roboto-Regular.abc.ttf")))

        // When
        let fontFile = try #require(FontFile(data: data))
        let fromNoData = FontFile(data: Data())
        let fromNoFile = FontFile(path: fontPath("Missing.ttf"))

        // Then
        #expect(fontFile.typefaces.count == 1)
        #expect(fontFile.typefaces[0].familyName == "Roboto")

        #expect(fromNoData == nil)
        #expect(fromNoFile == nil)
    }

    @Test func `variable font has a typeface per named style`() throws {
        // Given
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        // When
        let typefaces = fontFile.typefaces
        let axes = try #require(typefaces.first?.variationAxes)

        // Then
        #expect(typefaces.count == 18)

        #expect(typefaces[0].isVariable)
        #expect(typefaces[0].styleName == "Thin")
        #expect(typefaces[0].fullName == "Roboto Thin")
        #expect(typefaces[0].weight == .thin)
        #expect(typefaces[0].variationCoordinates == [100.0, 100.0])

        #expect(typefaces[3].styleName == "Regular")
        #expect(typefaces[3].fullName == "Roboto Regular")
        #expect(typefaces[3].weight == .regular)

        #expect(axes.map { $0.name } == ["Weight", "Width"])
        #expect(axes.map { $0.defaultValue } == [400.0, 100.0])
        #expect(typefaces[0].namedStyles?.count == 18)
    }

    @Test func `variation instance`() throws {
        // Given
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = fontFile.typefaces[3]
        let fixed = try #require(FontFile(path: fontPath("Roboto-Regular.abc.ttf"))).typefaces[0]

        // When
        let instance = try #require(base.variationInstance(forCoordinates: [100.0, 100.0]))
        let custom = try #require(base.variationInstance(forCoordinates: [123.0, 100.0]))
        let ofFixed = fixed.variationInstance(forCoordinates: [1.0])

        // Then
        #expect(instance.styleName == "Thin")
        #expect(instance.fullName == "Roboto Thin")

        // The coordinates that match no style leave the instance without them.
        #expect(custom.styleName == "")
        #expect(custom.fullName == "")
        #expect(custom.variationCoordinates == [123.0, 100.0])

        // The base is not changed.
        #expect(base.variationCoordinates == [400.0, 100.0])

        #expect(ofFixed == nil)
    }

    @Test func `axis flags`() throws {
        // Given
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.hidden.ttf")))

        // When
        let axes = try #require(fontFile.typefaces[0].variationAxes)

        // Then
        #expect(axes[0].flags.contains(.hiddenAxis))
        #expect(axes[1].flags.isEmpty)
    }

    @Test func `color font`() throws {
        // Given
        let path = fontPath("RocherColorGX.abc.ttf")

        // When
        let fontFile = try #require(FontFile(path: path))
        let typeface = try #require(fontFile.typefaces.first)

        // Then
        // The font has four instances, and a fifth one for its default coordinates.
        #expect(fontFile.typefaces.count == 5)

        #expect(typeface.styleName == "Regular")
        #expect(typeface.variationAxes?.map { $0.name } == ["Bevel", ""])
        #expect(typeface.paletteEntryNames?.count == 4)
        #expect(typeface.predefinedPalettes?.count == 11)
        #expect(typeface.associatedColors?.count == 4)
    }

    @Test func `color instance`() throws {
        // Given
        let typeface = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let colors = [UIColor.red, UIColor.green, UIColor.blue, UIColor.white]

        // When
        let instance = try #require(typeface.colorInstance(forColors: colors))
        let associated = try #require(instance.associatedColors)

        // Then
        #expect(associated.count == 4)
        #expect(associated[0] == UIColor.red)
        #expect(associated[2] == UIColor.blue)
        #expect(typeface.associatedColors == typeface.predefinedPalettes?[0].colors)
    }

    /// Reads the axes, styles and palettes of a font that is gone when the function returns.
    private func readPropertiesOfGoneFont(
    ) throws -> (axes: [VariationAxis], styles: [NamedStyle], palettes: [ColorPalette]) {
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf")))

        return (
            try #require(variable.typefaces[0].variationAxes),
            try #require(variable.typefaces[0].namedStyles),
            try #require(color.typefaces[0].predefinedPalettes)
        )
    }

    @Test func `font properties are values that outlive the typeface`() throws {
        // When
        let (axes, styles, palettes) = try readPropertiesOfGoneFont()

        // Then
        #expect(axes.map { $0.tag.rawValue } == [0x77676874, 0x77647468])
        #expect(Set(axes).count == 2)
        #expect(styles.count == 18)
        #expect(styles[0].styleName == "Thin")
        #expect(styles[0].coordinates == [100.0, 100.0])
        #expect(Set(styles).count == 18)
        #expect(palettes.count == 11)
        #expect(palettes[0].colors.count == 4)
        #expect(palettes[0] == palettes[0])
        #expect(palettes[0] != palettes[1])
    }

    @Test func `variation instances share the font properties`() throws {
        // Given
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = variable.typefaces[3]

        // When
        let instance = try #require(base.variationInstance(forCoordinates: [123.0, 100.0]))

        // Then
        // The instance is the one that asks first, and the base tells the same afterwards.
        #expect(instance.variationAxes?.count == 2)
        #expect(base.variationAxes == instance.variationAxes)
        #expect(base.namedStyles == instance.namedStyles)
        #expect(base.namedStyles?.count == 18)

        // What belongs to the instance is not shared.
        #expect(base.variationCoordinates == [400.0, 100.0])
        #expect(instance.variationCoordinates == [123.0, 100.0])
    }

    @Test func `color instances share the font properties`() throws {
        // Given
        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]

        // When
        let painted = try #require(color.colorInstance(forColors: [.red, .green, .blue, .white]))

        // Then
        #expect(painted.paletteEntryNames == color.paletteEntryNames)
        #expect(painted.predefinedPalettes == color.predefinedPalettes)
        #expect(painted.associatedColors == [.red, .green, .blue, .white])
        #expect(painted.associatedColors != color.associatedColors)
    }

    @Test func `font properties are read once from many threads`() throws {
        // Given
        let expected = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
            .typefaces[3]
        let expectedAxes = expected.variationAxes
        let expectedStyles = expected.namedStyles

        // None of the instances of a fresh typeface has asked for the properties yet.
        let fresh = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf"))).typefaces[3]
        let instances = [fresh] + (0 ..< 7).compactMap {
            fresh.variationInstance(forCoordinates: [CGFloat(100 + $0 * 50), 100.0])
        }
        let failures = FailureCounter()
        try #require(instances.count == 8)

        // When
        DispatchQueue.concurrentPerform(iterations: 400) { (iteration) in
            let typeface = instances[iteration % instances.count]

            failures.record(
                typeface.variationAxes == expectedAxes && typeface.namedStyles == expectedStyles
            )
        }

        // Then
        #expect(failures.value == 0)
    }

    @Test func `what a font does not have is nil`() throws {
        // Given
        let path = fontPath("Roboto-Regular.abc.ttf")

        // When
        let plain = try #require(FontFile(path: path)).typefaces[0]

        // Then
        #expect(plain.variationAxes == nil)
        #expect(plain.namedStyles == nil)
        #expect(plain.variationCoordinates == nil)
        #expect(plain.paletteEntryNames == nil)
        #expect(plain.predefinedPalettes == nil)
        #expect(plain.associatedColors == nil)
        #expect(plain.colorInstance(forColors: [.red]) == nil)
        #expect(plain.bitmapStrikes.isEmpty)
    }

    @Test func `a variable font without palettes has axes and no colors`() throws {
        // Given
        let path = fontPath("Roboto-Variable.abc.ttf")

        // When
        let variable = try #require(FontFile(path: path)).typefaces[0]

        // Then
        #expect(variable.variationAxes != nil)
        #expect(variable.paletteEntryNames == nil)
        #expect(variable.associatedColors == nil)
    }

    /// Coordinates that do not survive the conversion to the floats of Core, so reading them back
    /// from Core would not give the same ones.
    private let preciseCoordinates: [CGFloat] = [123.456789012345, 99.9999999999]

    private let preciseColors = [
        UIColor(red: 0.123456, green: 0.5, blue: 0.25, alpha: 0.3),
        UIColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0),
        UIColor(red: 0.0, green: 0.333333, blue: 0.0, alpha: 0.7),
        UIColor.white,
    ]

    @Test func `a variation instance tells the coordinates that it was created with`() throws {
        // Given
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let coordinates = preciseCoordinates
        try #require(coordinates != coordinates.map { CGFloat(Float($0)) })

        // When
        let instance = try #require(
            variable.typefaces[3].variationInstance(forCoordinates: coordinates)
        )

        // Then
        #expect(instance.variationCoordinates == coordinates)
    }

    @Test func `a variation instance of an instance tells its own coordinates`() throws {
        // Given
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let instance = try #require(
            variable.typefaces[3].variationInstance(forCoordinates: preciseCoordinates)
        )

        // When
        let again = try #require(instance.variationInstance(forCoordinates: [200.0, 90.5]))

        // Then
        #expect(again.variationCoordinates == [200.0, 90.5])
        #expect(instance.variationCoordinates == preciseCoordinates)
    }

    @Test func `a color instance tells the colors that it was created with`() throws {
        // Given
        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]

        // When
        let painted = try #require(color.colorInstance(forColors: preciseColors))

        // Then
        #expect(painted.associatedColors == preciseColors)
    }

    @Test func `a variation instance keeps the colors of a color instance`() throws {
        // Given
        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let painted = try #require(color.colorInstance(forColors: preciseColors))

        // When
        let moved = try #require(painted.variationInstance(forCoordinates: [0.5, 0.25]))

        // Then
        #expect(moved.variationCoordinates == [0.5, 0.25])
        #expect(moved.associatedColors == preciseColors)
    }

    @Test func `a color instance keeps the coordinates of a variation instance`() throws {
        // Given
        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let painted = try #require(color.colorInstance(forColors: preciseColors))
        let moved = try #require(painted.variationInstance(forCoordinates: [0.5, 0.25]))

        // When
        let repainted = try #require(moved.colorInstance(forColors: [.white, .black, .red, .blue]))

        // Then
        #expect(repainted.associatedColors == [.white, .black, .red, .blue])
        #expect(repainted.variationCoordinates == [0.5, 0.25])
        #expect(painted.associatedColors == preciseColors)
    }

    @Test func `names in Mac Roman`() throws {
        // Given
        let path = fontPath("nameID.dup.expected.ttf")

        // When
        let fontFile = try #require(FontFile(path: path))

        // Then
        #expect(fontFile.typefaces[0].familyName == "Roboto")
    }

    @Test func `axes and styles and palettes are made of their values`() throws {
        // Given
        let (axes, styles, palettes) = try readPropertiesOfGoneFont()

        // When
        let axis = VariationAxis(
            tag: axes[0].tag,
            name: axes[0].name,
            flags: axes[0].flags,
            defaultValue: axes[0].defaultValue,
            minValue: axes[0].minValue,
            maxValue: axes[0].maxValue
        )
        let style = NamedStyle(
            styleName: styles[0].styleName,
            coordinates: styles[0].coordinates,
            postScriptName: styles[0].postScriptName
        )
        let palette = ColorPalette(
            name: palettes[0].name,
            flags: palettes[0].flags,
            colors: palettes[0].colors
        )

        // Then
        #expect(axis == axes[0])
        #expect(axis != axes[1])

        #expect(style == styles[0])
        #expect(style != styles[1])

        #expect(palette == palettes[0])
        #expect(palette != palettes[1])
    }

    @Test func `bitmap strikes are values`() {
        // Given
        let strike = BitmapStrike(pixelWidth: 20.0, pixelHeight: 20.0)
        let same = BitmapStrike(pixelWidth: 20.0, pixelHeight: 20.0)
        let wider = BitmapStrike(pixelWidth: 32.0, pixelHeight: 20.0)

        // When
        let strikes: Set = [strike, same, wider]

        // Then
        #expect(strikes.count == 2)
    }
}
