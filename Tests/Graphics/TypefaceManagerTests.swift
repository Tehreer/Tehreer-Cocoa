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

    @Test func tags() throws {
        let first = try makeTypeface("Roboto-Regular.abc.ttf")
        let second = try makeTypeface("Roboto-Variable.abc.ttf")

        register(first, tag: 11)
        register(second)

        #expect(manager.typeface(forTag: 11) === first)
        #expect(manager.tag(of: first) == 11)
        #expect(manager.tag(of: second) == 0)
        #expect(manager.typeface(forTag: 12) == nil)

        manager.unregister(first)
        #expect(manager.typeface(forTag: 11) == nil)
        #expect(manager.tag(of: first) == 0)

        // The tag is free again.
        register(second.variationInstance(forCoordinates: [400.0, 100.0]) ?? second, tag: 11)
    }

    @Test func families() throws {
        let fontFile = try #require(FontFile(path: TestFonts.path("Roboto-Variable.abc.ttf")))
        let typefaces = fontFile.typefaces
        #expect(typefaces.count > 1)

        for typeface in typefaces {
            register(typeface, familyID: 7)
        }

        #expect(manager.familyID(of: typefaces[0]) == 7)

        let families = manager.availableFamilies.filter { $0.familyID == 7 }
        #expect(families.count == 1)
        #expect(families[0].typefaces.count == typefaces.count)

        let regular = manager.typeface(
            forFamilyID: 7,
            width: .normal,
            weight: .regular,
            slope: .plain
        )
        #expect(regular != nil)
        #expect(regular?.weight == .regular)

        let bold = manager.typeface(forFamilyID: 7, width: .normal, weight: .bold, slope: .plain)
        #expect(bold?.weight == .bold)

        // The typefaces with a family ID are still found by the name of their family.
        let byName = manager.typeface(
            forFamilyName: families[0].familyName.uppercased(),
            width: .normal,
            weight: .bold,
            slope: .plain
        )
        #expect(byName === bold)

        #expect(manager.typeface(
            forFamilyID: 0,
            width: .normal,
            weight: .regular,
            slope: .plain
        ) == nil)
        #expect(manager.typeface(
            forFamilyName: "No Such Family",
            width: .normal,
            weight: .regular,
            slope: .plain
        ) == nil)
    }

    @Test func `a family is found by its name`() throws {
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 21)

        let family = try #require(manager.typeFamily(byName: typeface.familyName.uppercased()))
        #expect(family.typefaces.contains { $0 === typeface })
        #expect(manager.typeFamily(byName: "No Such Family") == nil)
    }

    @Test func `families are equal by their typefaces`() throws {
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 22)

        func family() throws -> TypeFamily {
            return try #require(manager.availableFamilies.first { $0.familyID == 22 })
        }

        let first = try family()
        try #expect(first == family())
        try #expect(Set([first, family()]).count == 1)

        // Another object of the same font is another typeface.
        manager.unregister(typeface)
        try register(makeTypeface("Roboto-Regular.abc.ttf"), familyID: 22)
        try #expect(first != family())
    }

    @Test func `a family has a typeface after its typefaces are unregistered`() throws {
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface, familyID: 23)

        let family = try #require(manager.availableFamilies.first { $0.familyID == 23 })
        manager.unregister(typeface)

        #expect(family.typeface(forWidth: .normal, weight: .bold, slope: .plain) === typeface)
    }

    @Test func `available typefaces`() throws {
        let typeface = try makeTypeface("Roboto-Regular.abc.ttf")
        register(typeface)

        #expect(manager.availableTypefaces.contains { $0 === typeface })
        #expect(manager.typeface(byName: typeface.fullName.uppercased()) === typeface)

        let family = manager.typeface(
            forFamilyName: typeface.familyName,
            width: .normal,
            weight: .regular,
            slope: .plain
        )
        #expect(family != nil)
    }
}
