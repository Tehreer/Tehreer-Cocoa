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
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Regular.abc.ttf")))
        #expect(fontFile.typefaces.count == 1)

        let typeface = fontFile.typefaces[0]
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
        let data = try Data(contentsOf: URL(fileURLWithPath: fontPath("Roboto-Regular.abc.ttf")))
        let fontFile = try #require(FontFile(data: data))

        #expect(fontFile.typefaces.count == 1)
        #expect(fontFile.typefaces[0].familyName == "Roboto")

        #expect(FontFile(data: Data()) == nil)
        #expect(FontFile(path: fontPath("Missing.ttf")) == nil)
    }

    @Test func `variable font has a typeface per named style`() throws {
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let typefaces = fontFile.typefaces

        #expect(typefaces.count == 18)

        #expect(typefaces[0].isVariable)
        #expect(typefaces[0].styleName == "Thin")
        #expect(typefaces[0].fullName == "Roboto Thin")
        #expect(typefaces[0].weight == .thin)
        #expect(typefaces[0].variationCoordinates == [100.0, 100.0])

        #expect(typefaces[3].styleName == "Regular")
        #expect(typefaces[3].fullName == "Roboto Regular")
        #expect(typefaces[3].weight == .regular)

        let axes = try #require(typefaces[0].variationAxes)
        #expect(axes.map { $0.name } == ["Weight", "Width"])
        #expect(axes.map { $0.defaultValue } == [400.0, 100.0])
        #expect(typefaces[0].namedStyles?.count == 18)
    }

    @Test func `variation instance`() throws {
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = fontFile.typefaces[3]

        let instance = try #require(base.variationInstance(forCoordinates: [100.0, 100.0]))
        #expect(instance.styleName == "Thin")
        #expect(instance.fullName == "Roboto Thin")

        // The coordinates that match no style leave the instance without them.
        let custom = try #require(base.variationInstance(forCoordinates: [123.0, 100.0]))
        #expect(custom.styleName == "")
        #expect(custom.fullName == "")
        #expect(custom.variationCoordinates == [123.0, 100.0])

        // The base is not changed.
        #expect(base.variationCoordinates == [400.0, 100.0])

        let fixed = try #require(FontFile(path: fontPath("Roboto-Regular.abc.ttf"))).typefaces[0]
        #expect(fixed.variationInstance(forCoordinates: [1.0]) == nil)
    }

    @Test func `axis flags`() throws {
        let fontFile = try #require(FontFile(path: fontPath("Roboto-Variable.hidden.ttf")))
        let axes = try #require(fontFile.typefaces[0].variationAxes)

        #expect(axes[0].flags.contains(.hiddenAxis))
        #expect(axes[1].flags.isEmpty)
    }

    @Test func `color font`() throws {
        let fontFile = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf")))

        // The font has four instances, and a fifth one for its default coordinates.
        #expect(fontFile.typefaces.count == 5)

        let typeface = fontFile.typefaces[0]
        #expect(typeface.styleName == "Regular")
        #expect(typeface.variationAxes?.map { $0.name } == ["Bevel", ""])
        #expect(typeface.paletteEntryNames?.count == 4)
        #expect(typeface.predefinedPalettes?.count == 11)
        #expect(typeface.associatedColors?.count == 4)

        let colors = [UIColor.red, UIColor.green, UIColor.blue, UIColor.white]
        let instance = try #require(typeface.colorInstance(forColors: colors))
        let associated = try #require(instance.associatedColors)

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
        let (axes, styles, palettes) = try readPropertiesOfGoneFont()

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

    @Test func `instances share the font properties`() throws {
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = variable.typefaces[3]
        let instance = try #require(base.variationInstance(forCoordinates: [123.0, 100.0]))

        // The instance is the one that asks first, and the base tells the same afterwards.
        #expect(instance.variationAxes?.count == 2)
        #expect(base.variationAxes == instance.variationAxes)
        #expect(base.namedStyles == instance.namedStyles)
        #expect(base.namedStyles?.count == 18)

        // What belongs to the instance is not shared.
        #expect(base.variationCoordinates == [400.0, 100.0])
        #expect(instance.variationCoordinates == [123.0, 100.0])

        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let painted = try #require(color.colorInstance(forColors: [.red, .green, .blue, .white]))

        #expect(painted.paletteEntryNames == color.paletteEntryNames)
        #expect(painted.predefinedPalettes == color.predefinedPalettes)
        #expect(painted.associatedColors == [.red, .green, .blue, .white])
        #expect(painted.associatedColors != color.associatedColors)
    }

    @Test func `font properties are read once from many threads`() throws {
        let expected = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
            .typefaces[3]
        let expectedAxes = expected.variationAxes
        let expectedStyles = expected.namedStyles

        // The instances of a fresh typeface ask for the properties at the same time.
        let fresh = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf"))).typefaces[3]
        let instances = [fresh] + (0 ..< 7).compactMap {
            fresh.variationInstance(forCoordinates: [CGFloat(100 + $0 * 50), 100.0])
        }
        let failures = FailureCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { (iteration) in
            let typeface = instances[iteration % instances.count]

            failures.record(
                typeface.variationAxes == expectedAxes && typeface.namedStyles == expectedStyles
            )
        }

        #expect(instances.count == 8)
        #expect(failures.value == 0)
    }

    @Test func `what a font does not have is nil`() throws {
        let plain = try #require(FontFile(path: fontPath("Roboto-Regular.abc.ttf"))).typefaces[0]

        #expect(plain.variationAxes == nil)
        #expect(plain.namedStyles == nil)
        #expect(plain.variationCoordinates == nil)
        #expect(plain.paletteEntryNames == nil)
        #expect(plain.predefinedPalettes == nil)
        #expect(plain.associatedColors == nil)
        #expect(plain.colorInstance(forColors: [.red]) == nil)
        #expect(plain.bitmapStrikes.isEmpty)

        // A variable font without color palettes has no colors, and a color font has axes.
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        #expect(variable.typefaces[0].variationAxes != nil)
        #expect(variable.typefaces[0].paletteEntryNames == nil)
        #expect(variable.typefaces[0].associatedColors == nil)
    }

    @Test func `instances tell what they were created with`() throws {
        let variable = try #require(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))

        // The values do not survive the conversion to the floats of Core, so reading them back
        // from Core would not give the same ones.
        let given: [CGFloat] = [123.456789012345, 99.9999999999]
        #expect(given != given.map { CGFloat(Float($0)) })

        let instance = try #require(variable.typefaces[3].variationInstance(forCoordinates: given))
        #expect(instance.variationCoordinates == given)

        // A variation instance of an instance tells its own coordinates.
        let again = try #require(instance.variationInstance(forCoordinates: [200.0, 90.5]))
        #expect(again.variationCoordinates == [200.0, 90.5])
        #expect(instance.variationCoordinates == given)

        let color = try #require(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let colors = [
            UIColor(red: 0.123456, green: 0.5, blue: 0.25, alpha: 0.3),
            UIColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.0, green: 0.333333, blue: 0.0, alpha: 0.7),
            UIColor.white,
        ]

        let painted = try #require(color.colorInstance(forColors: colors))
        #expect(painted.associatedColors == colors)

        // Each kind of instance keeps what the other kind of instance gave, in both orders.
        let moved = try #require(painted.variationInstance(forCoordinates: [0.5, 0.25]))
        #expect(moved.variationCoordinates == [0.5, 0.25])
        #expect(moved.associatedColors == colors)

        let repainted = try #require(moved.colorInstance(forColors: [.white, .black, .red, .blue]))
        #expect(repainted.associatedColors == [.white, .black, .red, .blue])
        #expect(repainted.variationCoordinates == [0.5, 0.25])
        #expect(painted.associatedColors == colors)
    }

    @Test func `names in Mac Roman`() throws {
        let fontFile = try #require(FontFile(path: fontPath("nameID.dup.expected.ttf")))
        #expect(fontFile.typefaces[0].familyName == "Roboto")
    }

    @Test func `axes and styles and palettes are made of their values`() throws {
        let (axes, styles, palettes) = try readPropertiesOfGoneFont()

        let axis = VariationAxis(
            tag: axes[0].tag,
            name: axes[0].name,
            flags: axes[0].flags,
            defaultValue: axes[0].defaultValue,
            minValue: axes[0].minValue,
            maxValue: axes[0].maxValue
        )
        #expect(axis == axes[0])
        #expect(axis != axes[1])

        let style = NamedStyle(
            styleName: styles[0].styleName,
            coordinates: styles[0].coordinates,
            postScriptName: styles[0].postScriptName
        )
        #expect(style == styles[0])
        #expect(style != styles[1])

        let palette = ColorPalette(
            name: palettes[0].name,
            flags: palettes[0].flags,
            colors: palettes[0].colors
        )
        #expect(palette == palettes[0])
        #expect(palette != palettes[1])
    }

    @Test func `bitmap strikes are values`() {
        let strikes: Set = [
            BitmapStrike(pixelWidth: 20.0, pixelHeight: 20.0),
            BitmapStrike(pixelWidth: 20.0, pixelHeight: 20.0),
            BitmapStrike(pixelWidth: 32.0, pixelHeight: 20.0),
        ]

        #expect(strikes.count == 2)
    }
}
