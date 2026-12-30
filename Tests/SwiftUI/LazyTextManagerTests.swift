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

import Foundation
import Testing
@testable import TehreerCocoa

@MainActor
struct LazyTextManagerTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]
    private let url = URL(string: "https://example.com/a-long-path")!

    private func typesetter(linking range: Range<Int>) -> Typesetter {
        var typesetter = Typesetter(string: "abc abc abc", defaultAttributes: [.typeface(typeface)])
        typesetter.setAttribute(.link(url), inCodeUnitRange: range)
        // A change of another attribute splits the run, but not the link.
        typesetter.setAttribute(
            .typeSize(20.0),
            inCodeUnitRange: range.lowerBound ..< range.lowerBound + 1
        )

        return typesetter
    }

    @available(iOS 15.0, *)
    private func manager(_ configure: (inout TextProperties) -> Void) async throws -> LazyTextManager {
        var properties = TextProperties()
        configure(&properties)

        let manager = LazyTextManager()
        manager.updateScrollWidth(300.0)
        manager.updateProperties(properties)

        for _ in 0 ..< 500 where manager.textFrame == nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        #expect(manager.textFrame != nil)

        return manager
    }

    @available(iOS 15.0, *)
    @Test func `a link of a given typesetter is found`() async throws {
        // Given
        let manager = try await manager { $0.typesetter = self.typesetter(linking: 4 ..< 7) }

        // When
        let link = try #require(manager.link(forCodeUnitAt: 5))
        let before = manager.link(forCodeUnitAt: 0)
        let after = manager.link(forCodeUnitAt: 11)

        // Then
        #expect(link.url == url)
        #expect(link.codeUnitRange == 4 ..< 7)
        #expect(before == nil)
        #expect(after == nil)
    }

    @available(iOS 15.0, *)
    @Test func `a link of an attributed string is found`() async throws {
        // Given
        let text = NSMutableAttributedString(string: "abc abc abc")
        text.addAttribute(.link, value: url, range: NSRange(location: 8, length: 3))

        let manager = try await manager {
            $0.attributedString = text
            $0.typeface = self.typeface
        }

        // When
        let link = try #require(manager.link(forCodeUnitAt: 9))
        let before = manager.link(forCodeUnitAt: 5)

        // Then
        #expect(link.url == url)
        #expect(link.codeUnitRange == 8 ..< 11)
        #expect(before == nil)
    }

    @available(iOS 15.0, *)
    @Test func `the links follow a change of the typesetter`() async throws {
        // Given
        let manager = try await manager { $0.typesetter = self.typesetter(linking: 4 ..< 7) }

        var properties = TextProperties()
        properties.typesetter = typesetter(linking: 0 ..< 3)

        // When
        manager.updateProperties(properties)

        // Then
        #expect(manager.link(forCodeUnitAt: 5) == nil)
        #expect(manager.link(forCodeUnitAt: 1)?.codeUnitRange == 0 ..< 3)
    }
}
