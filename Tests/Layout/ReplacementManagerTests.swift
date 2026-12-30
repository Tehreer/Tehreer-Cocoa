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

import Testing
import UIKit
@testable import TehreerCocoa

private final class Box: TextReplacement {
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

struct ReplacementManagerTests {
    @Test func `an object has one replacement`() {
        // Given
        let manager = ReplacementManager()
        let box = Box()

        // When
        let trReplacement = manager.trReplacement(for: box)
        let again = manager.trReplacement(for: box)
        let ofAnother = manager.trReplacement(for: Box())

        // Then
        #expect(trReplacement != nil)
        #expect(again == trReplacement)
        #expect(ofAnother != trReplacement)
    }

    @Test func `an actor can be a replacement`() {
        // Given
        let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]
        let box = ActorBox()

        let source = NSMutableAttributedString(string: "a\u{FFFC}b")
        source.addAttribute(.replacement, value: box, range: NSRange(location: 1, length: 1))

        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]

        // When
        let text = Typesetter(text: source, defaultAttributes: defaults)
        let same = Typesetter(text: source, defaultAttributes: defaults)

        // Then
        #expect(text == same)
        #expect(text.attribute(.replacement, forCodeUnitAt: 1) == .replacement(box))
    }

    @Test func `objects that are gone do not pile up`() {
        // Given
        let manager = ReplacementManager()
        let kept = Box()
        let trReplacement = manager.trReplacement(for: kept)

        // When
        for _ in 0 ..< 1000 {
            _ = manager.trReplacement(for: Box())
        }

        // Then
        #expect(manager.count <= ReplacementManager.minimumSweepCount)
        #expect(manager.trReplacement(for: kept) == trReplacement)
    }

    @Test func `many threads get the same replacement`() {
        // Given
        let manager = ReplacementManager()
        let box = Box()
        // The pointer is compared as its address, which can be sent to the other threads.
        let address = manager.trReplacement(for: box).map { Int(bitPattern: $0) }
        let failures = FailureCounter()

        // When
        DispatchQueue.concurrentPerform(iterations: 400) { _ in
            _ = manager.trReplacement(for: Box())
            failures.record(manager.trReplacement(for: box).map { Int(bitPattern: $0) } == address)
        }

        // Then
        #expect(failures.value == 0)
    }
}
