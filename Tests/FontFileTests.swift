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


import XCTest
@testable import TehreerCocoa

/// Tests of the font files and the typefaces that they create, which come from Tehreer Core. The
/// fonts are the small ones that Core uses for its own tests.
final class FontFileTests: XCTestCase {
    private func fontPath(_ name: String) -> String {
        return TestFonts.path(name)
    }

    func testStaticFont() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("Roboto-Regular.abc.ttf")))
        XCTAssertEqual(fontFile.typefaces.count, 1)

        let typeface = fontFile.typefaces[0]
        XCTAssertFalse(typeface.isVariable)
        XCTAssertEqual(typeface.familyName, "Roboto")
        XCTAssertEqual(typeface.styleName, "Regular")
        XCTAssertEqual(typeface.fullName, "Roboto Regular")
        XCTAssertEqual(typeface.weight, .regular)
        XCTAssertEqual(typeface.unitsPerEm, 2048)
        XCTAssertEqual(typeface.ascent, 1900)
        XCTAssertEqual(typeface.descent, 500)

        XCTAssertEqual(typeface.glyphID(forCodePoint: 0x61), 1)
        XCTAssertEqual(typeface.glyphID(forCodePoint: 0x7A), 0)
        XCTAssertEqual(typeface.advance(forGlyph: 1, typeSize: 2048.0, vertical: false), 1114.0)
        XCTAssertNotNil(typeface.path(forGlyph: 1, typeSize: 2048.0, transform: nil))
    }

    func testFontFromData() throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: fontPath("Roboto-Regular.abc.ttf")))
        let fontFile = try XCTUnwrap(FontFile(data: data))

        XCTAssertEqual(fontFile.typefaces.count, 1)
        XCTAssertEqual(fontFile.typefaces[0].familyName, "Roboto")

        XCTAssertNil(FontFile(data: Data()))
        XCTAssertNil(FontFile(path: fontPath("Missing.ttf")))
    }

    func testVariableFontHasATypefacePerNamedStyle() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let typefaces = fontFile.typefaces

        XCTAssertEqual(typefaces.count, 18)

        XCTAssertTrue(typefaces[0].isVariable)
        XCTAssertEqual(typefaces[0].styleName, "Thin")
        XCTAssertEqual(typefaces[0].fullName, "Roboto Thin")
        XCTAssertEqual(typefaces[0].weight, .thin)
        XCTAssertEqual(typefaces[0].variationCoordinates, [100.0, 100.0])

        XCTAssertEqual(typefaces[3].styleName, "Regular")
        XCTAssertEqual(typefaces[3].fullName, "Roboto Regular")
        XCTAssertEqual(typefaces[3].weight, .regular)

        let axes = try XCTUnwrap(typefaces[0].variationAxes)
        XCTAssertEqual(axes.map { $0.name }, ["Weight", "Width"])
        XCTAssertEqual(axes.map { $0.defaultValue }, [400.0, 100.0])
        XCTAssertEqual(typefaces[0].namedStyles?.count, 18)
    }

    func testVariationInstance() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = fontFile.typefaces[3]

        let instance = try XCTUnwrap(base.variationInstance(forCoordinates: [100.0, 100.0]))
        XCTAssertEqual(instance.styleName, "Thin")
        XCTAssertEqual(instance.fullName, "Roboto Thin")

        // The coordinates that match no style leave the instance without them.
        let custom = try XCTUnwrap(base.variationInstance(forCoordinates: [123.0, 100.0]))
        XCTAssertEqual(custom.styleName, "")
        XCTAssertEqual(custom.fullName, "")
        XCTAssertEqual(custom.variationCoordinates, [123.0, 100.0])

        // The base is not changed.
        XCTAssertEqual(base.variationCoordinates, [400.0, 100.0])

        let fixed = try XCTUnwrap(FontFile(path: fontPath("Roboto-Regular.abc.ttf"))).typefaces[0]
        XCTAssertNil(fixed.variationInstance(forCoordinates: [1.0]))
    }

    func testAxisFlags() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.hidden.ttf")))
        let axes = try XCTUnwrap(fontFile.typefaces[0].variationAxes)

        XCTAssertTrue(axes[0].flags.contains(.hiddenAxis))
        XCTAssertTrue(axes[1].flags.isEmpty)
    }

    func testColorFont() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("RocherColorGX.abc.ttf")))

        // The font has four instances, and a fifth one for its default coordinates.
        XCTAssertEqual(fontFile.typefaces.count, 5)

        let typeface = fontFile.typefaces[0]
        XCTAssertEqual(typeface.styleName, "Regular")
        XCTAssertEqual(typeface.variationAxes?.map { $0.name }, ["Bevel", ""])
        XCTAssertEqual(typeface.paletteEntryNames?.count, 4)
        XCTAssertEqual(typeface.predefinedPalettes?.count, 11)
        XCTAssertEqual(typeface.associatedColors?.count, 4)

        let colors = [UIColor.red, UIColor.green, UIColor.blue, UIColor.white]
        let instance = try XCTUnwrap(typeface.colorInstance(forColors: colors))
        let associated = try XCTUnwrap(instance.associatedColors)

        XCTAssertEqual(associated.count, 4)
        XCTAssertEqual(associated[0], UIColor.red)
        XCTAssertEqual(associated[2], UIColor.blue)
        XCTAssertEqual(typeface.associatedColors, typeface.predefinedPalettes?[0].colors)
    }

    /// Reads the axes, styles and palettes of a font that is gone when the function returns.
    private func readPropertiesOfGoneFont(
    ) throws -> (axes: [VariationAxis], styles: [NamedStyle], palettes: [ColorPalette]) {
        let variable = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let color = try XCTUnwrap(FontFile(path: fontPath("RocherColorGX.abc.ttf")))

        return (
            try XCTUnwrap(variable.typefaces[0].variationAxes),
            try XCTUnwrap(variable.typefaces[0].namedStyles),
            try XCTUnwrap(color.typefaces[0].predefinedPalettes)
        )
    }

    func testFontPropertiesAreValuesThatOutliveTheTypeface() throws {
        let (axes, styles, palettes) = try readPropertiesOfGoneFont()

        XCTAssertEqual(axes.map { $0.tag.rawValue }, [0x77676874, 0x77647468])
        XCTAssertEqual(Set(axes).count, 2)
        XCTAssertEqual(styles.count, 18)
        XCTAssertEqual(styles[0].styleName, "Thin")
        XCTAssertEqual(styles[0].coordinates, [100.0, 100.0])
        XCTAssertEqual(Set(styles).count, 18)
        XCTAssertEqual(palettes.count, 11)
        XCTAssertEqual(palettes[0].colors.count, 4)
        XCTAssertEqual(palettes[0], palettes[0])
        XCTAssertNotEqual(palettes[0], palettes[1])
    }

    func testInstancesShareTheFontProperties() throws {
        let variable = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        let base = variable.typefaces[3]
        let instance = try XCTUnwrap(base.variationInstance(forCoordinates: [123.0, 100.0]))

        // The instance is the one that asks first, and the base tells the same afterwards.
        XCTAssertEqual(instance.variationAxes?.count, 2)
        XCTAssertEqual(base.variationAxes, instance.variationAxes)
        XCTAssertEqual(base.namedStyles, instance.namedStyles)
        XCTAssertEqual(base.namedStyles?.count, 18)

        // What belongs to the instance is not shared.
        XCTAssertEqual(base.variationCoordinates, [400.0, 100.0])
        XCTAssertEqual(instance.variationCoordinates, [123.0, 100.0])

        let color = try XCTUnwrap(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let painted = try XCTUnwrap(color.colorInstance(forColors: [.red, .green, .blue, .white]))

        XCTAssertEqual(painted.paletteEntryNames, color.paletteEntryNames)
        XCTAssertEqual(painted.predefinedPalettes, color.predefinedPalettes)
        XCTAssertEqual(painted.associatedColors, [.red, .green, .blue, .white])
        XCTAssertNotEqual(painted.associatedColors, color.associatedColors)
    }

    func testFontPropertiesAreReadOnceFromManyThreads() throws {
        let expected = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
            .typefaces[3]
        let expectedAxes = expected.variationAxes
        let expectedStyles = expected.namedStyles

        // The instances of a fresh typeface ask for the properties at the same time.
        let fresh = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf"))).typefaces[3]
        let instances = [fresh] + (0 ..< 7).compactMap {
            fresh.variationInstance(forCoordinates: [CGFloat(100 + $0 * 50), 100.0])
        }
        let failures = PropertiesCounter()

        DispatchQueue.concurrentPerform(iterations: 400) { (iteration) in
            let typeface = instances[iteration % instances.count]

            failures.record(
                typeface.variationAxes == expectedAxes && typeface.namedStyles == expectedStyles
            )
        }

        XCTAssertEqual(instances.count, 8)
        XCTAssertEqual(failures.value, 0)
    }

    func testWhatAFontDoesNotHaveIsNil() throws {
        let plain = try XCTUnwrap(FontFile(path: fontPath("Roboto-Regular.abc.ttf"))).typefaces[0]

        XCTAssertNil(plain.variationAxes)
        XCTAssertNil(plain.namedStyles)
        XCTAssertNil(plain.variationCoordinates)
        XCTAssertNil(plain.paletteEntryNames)
        XCTAssertNil(plain.predefinedPalettes)
        XCTAssertNil(plain.associatedColors)
        XCTAssertNil(plain.colorInstance(forColors: [.red]))
        XCTAssertTrue(plain.bitmapStrikes.isEmpty)

        // A variable font without color palettes has no colors, and a color font has axes.
        let variable = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))
        XCTAssertNotNil(variable.typefaces[0].variationAxes)
        XCTAssertNil(variable.typefaces[0].paletteEntryNames)
        XCTAssertNil(variable.typefaces[0].associatedColors)
    }

    func testInstancesTellWhatTheyWereCreatedWith() throws {
        let variable = try XCTUnwrap(FontFile(path: fontPath("Roboto-Variable.abc.ttf")))

        // The values do not survive the conversion to the floats of Core, so reading them back
        // from Core would not give the same ones.
        let given: [CGFloat] = [123.456789012345, 99.9999999999]
        XCTAssertNotEqual(given, given.map { CGFloat(Float($0)) })

        let instance = try XCTUnwrap(variable.typefaces[3].variationInstance(forCoordinates: given))
        XCTAssertEqual(instance.variationCoordinates, given)

        // A variation instance of an instance tells its own coordinates.
        let again = try XCTUnwrap(instance.variationInstance(forCoordinates: [200.0, 90.5]))
        XCTAssertEqual(again.variationCoordinates, [200.0, 90.5])
        XCTAssertEqual(instance.variationCoordinates, given)

        let color = try XCTUnwrap(FontFile(path: fontPath("RocherColorGX.abc.ttf"))).typefaces[0]
        let colors = [
            UIColor(red: 0.123456, green: 0.5, blue: 0.25, alpha: 0.3),
            UIColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.0, green: 0.333333, blue: 0.0, alpha: 0.7),
            UIColor.white,
        ]

        let painted = try XCTUnwrap(color.colorInstance(forColors: colors))
        XCTAssertEqual(painted.associatedColors, colors)

        // Each kind of instance keeps what the other kind of instance gave, in both orders.
        let moved = try XCTUnwrap(painted.variationInstance(forCoordinates: [0.5, 0.25]))
        XCTAssertEqual(moved.variationCoordinates, [0.5, 0.25])
        XCTAssertEqual(moved.associatedColors, colors)

        let repainted = try XCTUnwrap(moved.colorInstance(forColors: [.white, .black, .red, .blue]))
        XCTAssertEqual(repainted.associatedColors, [.white, .black, .red, .blue])
        XCTAssertEqual(repainted.variationCoordinates, [0.5, 0.25])
        XCTAssertEqual(painted.associatedColors, colors)
    }

    func testNamesInMacRoman() throws {
        let fontFile = try XCTUnwrap(FontFile(path: fontPath("nameID.dup.expected.ttf")))
        XCTAssertEqual(fontFile.typefaces[0].familyName, "Roboto")
    }
}

/// Counts the results that went wrong, from any thread.
private final class PropertiesCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }

        return count
    }

    func record(_ isRight: Bool) {
        lock.lock()
        count += isRight ? 0 : 1
        lock.unlock()
    }
}
