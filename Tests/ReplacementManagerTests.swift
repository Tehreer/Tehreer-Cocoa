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

private final class Box: TextReplacement, Sendable {
    var ascent: CGFloat { 10.0 }
    var descent: CGFloat { 2.0 }
    var leading: CGFloat { 0.0 }
    var width: CGFloat { 30.0 }
    func draw(in context: CGContext) { }
}

private actor ActorBox: TextReplacement {
    nonisolated var ascent: CGFloat { 10.0 }
    nonisolated var descent: CGFloat { 2.0 }
    nonisolated var leading: CGFloat { 0.0 }
    nonisolated var width: CGFloat { 30.0 }
    nonisolated func draw(in context: CGContext) { }
}

final class ReplacementManagerTests: XCTestCase {
    func testAnObjectHasOneReplacement() {
        let manager = ReplacementManager()
        let box = Box()

        let core = manager.core(for: box)

        XCTAssertNotNil(core)
        XCTAssertEqual(manager.core(for: box), core)
        XCTAssertNotEqual(manager.core(for: Box()), core)
    }

    func testAnActorCanBeAReplacement() {
        let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]
        let box = ActorBox()

        let source = NSMutableAttributedString(string: "a\u{FFFC}b")
        source.addAttribute(.replacement, value: box, range: NSRange(location: 1, length: 1))

        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let text = Typesetter(text: source, defaultAttributes: defaults)

        XCTAssertEqual(text, Typesetter(text: source, defaultAttributes: defaults))
        XCTAssertEqual(text.attribute(.replacement, at: 1), .replacement(box))
    }

    func testObjectsThatAreGoneDoNotPileUp() {
        let manager = ReplacementManager()
        let kept = Box()
        let core = manager.core(for: kept)

        for _ in 0 ..< 1000 {
            _ = manager.core(for: Box())
        }

        XCTAssertLessThanOrEqual(manager.count, ReplacementManager.minimumSweepCount)
        XCTAssertEqual(manager.core(for: kept), core)
    }

    func testManyThreadsGetTheSameReplacement() {
        let manager = ReplacementManager()
        let box = Box()
        // The pointer is compared as its address, which can be sent to the other threads.
        let address = manager.core(for: box).map { Int(bitPattern: $0) }

        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            _ = manager.core(for: Box())
            XCTAssertEqual(manager.core(for: box).map { Int(bitPattern: $0) }, address)
        }
    }
}
