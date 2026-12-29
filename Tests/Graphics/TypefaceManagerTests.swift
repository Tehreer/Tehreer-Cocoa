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
@testable import TehreerCocoa

/// Tests of the typeface manager, which keeps its registry in Core. They run one at a time, as the
/// registry is shared by the process.
@Suite(.serialized)
final class TypefaceManagerTests {
    private let manager = TypefaceManager.default
    private var registered: [Typeface] = []

    deinit {
        for typeface in registered {
            manager.unregister(typeface)
        }
    }

    private func makeTypeface(_ name: String, index: Int = 0) throws -> Typeface {
        let fontFile = try #require(FontFile(path: TestFonts.path(name)))

        return fontFile.typefaces[index]
    }

    private func register(_ typeface: Typeface, tag: TypefaceTag = 0, familyID: TypeFamilyID = 0) {
        manager.register(typeface, forTag: tag, familyID: familyID)
        registered.append(typeface)
    }

    @Test func `a typeface is found by its tag`() throws {
        // Given
        let first = try makeTypeface("Roboto-Regular.abc.ttf")
        let second = try makeTypeface("Roboto-Variable.abc.ttf")

        // When
        register(first, tag: 11)
        register(second)

        // Then
        #expect(manager.typeface(forTag: 11) === first)
        #expect(manager.tag(of: first) == 11)
        #expect(manager.tag(of: second) == 0)
        #expect(manager.typeface(forTag: 12) == nil)
    }

    @Test func `a typeface that is unregistered has no tag`() throws {
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, tag: 11)

        // When
        manager.unregister(typeface)

        // Then
        #expect(manager.typeface(forTag: 11) == nil)
        #expect(manager.tag(of: typeface) == 0)
    }

    @Test func `the tag of an unregistered typeface is free again`() throws {
        // Given
        let first = try makeTypeface("Roboto-Regular.abc.ttf")
        let second = try makeTypeface("Roboto-Variable.abc.ttf")
        register(first, tag: 11)
        manager.unregister(first)

        // When
        register(second, tag: 11)

        // Then
        #expect(manager.typeface(forTag: 11) === second)
    }

    /// Registers all typefaces of the variable font in a family.
    private func registerVariableTypefaces(familyID: TypeFamilyID) throws -> [Typeface] {
        let fontFile = try #require(FontFile(path: TestFonts.path("Roboto-Variable.abc.ttf")))
        let typefaces = fontFile.typefaces
        try #require(typefaces.count > 1)

        for typeface in typefaces {
            register(typeface, familyID: familyID)
        }

        return typefaces
    }

    @Test func `typefaces with the same family ID are in one family`() throws {
        // When
        let typefaces = try registerVariableTypefaces(familyID: 7)

        // Then
        #expect(manager.familyID(of: typefaces[0]) == 7)

        let families = manager.availableFamilies.filter { $0.familyID == 7 }
        #expect(families.count == 1)
        #expect(families.first?.typefaces.count == typefaces.count)
    }

    @Test func `a typeface of a family is found by its style`() throws {
        // Given
        _ = try registerVariableTypefaces(familyID: 7)

        // When
        let regular = manager.typeface(
            forFamilyID: 7,
            width: .normal,
            weight: .regular,
            slope: .plain
        )
        let bold = manager.typeface(forFamilyID: 7, width: .normal, weight: .bold, slope: .plain)

        // Then
        #expect(regular != nil)
        #expect(regular?.weight == .regular)
        #expect(bold?.weight == .bold)
    }

    @Test func `typefaces with a family ID are still found by their family name`() throws {
        // Given
        let typefaces = try registerVariableTypefaces(familyID: 7)
        let bold = try #require(
            manager.typeface(forFamilyID: 7, width: .normal, weight: .bold, slope: .plain)
        )

        // When
        let byName = manager.typeface(
            forFamilyName: typefaces[0].familyName.uppercased(),
            width: .normal,
            weight: .bold,
            slope: .plain
        )

        // Then
        #expect(byName === bold)
    }

    @Test func `an unknown family has no typeface`() throws {
        // Given
        _ = try registerVariableTypefaces(familyID: 7)

        // When
        let ofNoID = manager.typeface(
            forFamilyID: 0,
            width: .normal,
            weight: .regular,
            slope: .plain
        )
        let ofUnknownName = manager.typeface(
            forFamilyName: "No Such Family",
            width: .normal,
            weight: .regular,
            slope: .plain
        )

        // Then
        #expect(ofNoID == nil)
        #expect(ofUnknownName == nil)
    }

    @Test func `a family is found by its name`() throws {
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 21)

        // When
        let family = try #require(manager.typeFamily(byName: typeface.familyName.uppercased()))
        let unknown = manager.typeFamily(byName: "No Such Family")

        // Then
        #expect(family.typefaces.contains { $0 === typeface })
        #expect(unknown == nil)
    }

    private func family(withID familyID: TypeFamilyID) throws -> TypeFamily {
        return try #require(manager.availableFamilies.first { $0.familyID == familyID })
    }

    @Test func `families of the same typefaces are equal`() throws {
        // Given
        register(try makeTypeface("Roboto-Regular.abc.ttf"), familyID: 22)

        // When
        let first = try family(withID: 22)
        let second = try family(withID: 22)

        // Then
        #expect(first == second)
        #expect(Set([first, second]).count == 1)
    }

    @Test func `families of separate typefaces of the same font are not equal`() throws {
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 22)
        let first = try family(withID: 22)

        // When
        manager.unregister(typeface)
        register(try makeTypeface("Roboto-Regular.abc.ttf"), familyID: 22)
        let replaced = try family(withID: 22)

        // Then
        #expect(first != replaced)
    }

    @Test func `a family has a typeface after its typefaces are unregistered`() throws {
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 23)
        let family = try #require(manager.availableFamilies.first { $0.familyID == 23 })

        // When
        manager.unregister(typeface)

        // Then
        #expect(family.typeface(forWidth: .normal, weight: .bold, slope: .plain) === typeface)
    }

    @Test func `available typefaces`() throws {
        // Given
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")

        // When
        register(typeface)

        // Then
        #expect(manager.availableTypefaces.contains { $0 === typeface })
        #expect(manager.typeface(byName: typeface.fullName.uppercased()) === typeface)

        let ofFamily = manager.typeface(
            forFamilyName: typeface.familyName,
            width: .normal,
            weight: .regular,
            slope: .plain
        )
        #expect(ofFamily != nil)
    }
}
