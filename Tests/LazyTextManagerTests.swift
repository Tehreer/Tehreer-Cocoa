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

import XCTest
@testable import TehreerCocoa

@available(iOS 15.0, *)
@MainActor
final class LazyTextManagerTests: XCTestCase {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]
    private let url = URL(string: "https://example.com/a-long-path")!

    private func typesetter(linking range: Range<Int>) -> Typesetter {
        var typesetter = Typesetter(string: "abc abc abc", defaultAttributes: [.typeface(typeface)])
        typesetter.setAttribute(.link(url), in: range)
        // A change of another attribute splits the run, but not the link.
        typesetter.setAttribute(.typeSize(20.0), in: range.lowerBound ..< range.lowerBound + 1)

        return typesetter
    }

    private func manager(_ configure: (inout TextProperties) -> Void) async throws -> LazyTextManager {
        var properties = TextProperties()
        configure(&properties)

        let manager = LazyTextManager()
        manager.updateScrollWidth(300.0)
        manager.updateProperties(properties)

        for _ in 0 ..< 500 where manager.textFrame == nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertNotNil(manager.textFrame)

        return manager
    }

    func testALinkOfAGivenTypesetterIsFound() async throws {
        let manager = try await manager { $0.typesetter = self.typesetter(linking: 4 ..< 7) }

        let link = try XCTUnwrap(manager.link(atCodeUnit: 5))
        XCTAssertEqual(link.url, url)
        XCTAssertEqual(link.codeUnitRange, 4 ..< 7)
        XCTAssertNil(manager.link(atCodeUnit: 0))
        XCTAssertNil(manager.link(atCodeUnit: 11))
    }

    func testALinkOfAnAttributedStringIsFound() async throws {
        let text = NSMutableAttributedString(string: "abc abc abc")
        text.addAttribute(.link, value: url, range: NSRange(location: 8, length: 3))

        let manager = try await manager {
            $0.attributedString = text
            $0.typeface = self.typeface
        }

        let link = try XCTUnwrap(manager.link(atCodeUnit: 9))
        XCTAssertEqual(link.url, url)
        XCTAssertEqual(link.codeUnitRange, 8 ..< 11)
        XCTAssertNil(manager.link(atCodeUnit: 5))
    }

    func testTheLinksFollowAChangeOfTheTypesetter() async throws {
        let manager = try await manager { $0.typesetter = self.typesetter(linking: 4 ..< 7) }

        var properties = TextProperties()
        properties.typesetter = typesetter(linking: 0 ..< 3)
        manager.updateProperties(properties)

        XCTAssertNil(manager.link(atCodeUnit: 5))
        XCTAssertEqual(manager.link(atCodeUnit: 1)?.codeUnitRange, 0 ..< 3)
    }
}
