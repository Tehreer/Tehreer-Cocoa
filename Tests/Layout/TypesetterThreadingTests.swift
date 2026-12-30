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

private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]
private var defaults: [Attribute] {
    return [.typeface(typeface), .typeSize(10.0)]
}

private func makeAttributedString() -> NSAttributedString {
    let text = NSMutableAttributedString(string: String(repeating: "abc ", count: 50))
    text.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 4, length: 8))

    return text
}

private func read(_ text: Typesetter) -> Int {
    let length = text.length
    var total = text.string.utf16.count + text.attributedString.length

    total += text.attributes(forCodeUnitAt: 0)?.length ?? 0
    total += text.findBoundary(fromCodeUnitIndex: 1, type: .word, direction: .forward) ?? 0
    total += text.makeSimpleLine(codeUnitRange: 0 ..< min(length, 20)).codeUnitRange.count

    return total
}

/// Tests of a `Typesetter` that is used from many threads. They are meant to run under the Thread
/// Sanitizer too, which reports the races that the assertions cannot see.
struct TypesetterThreadingTests {
    private let iterations = 400

    /// An immutable text is read by many threads, which share its caches.
    @Test func `reading an immutable text`() {
        // Given
        let text = Typesetter(text: makeAttributedString(), defaultAttributes: defaults)
        let expected = read(text)
        let wrong = FailureCounter()

        // When
        DispatchQueue.concurrentPerform(iterations: iterations) { _ in
            let fresh = Typesetter(text: makeAttributedString(), defaultAttributes: defaults)
            _ = fresh.string

            wrong.record(read(text) == expected)
        }

        // Then
        #expect(wrong.value == 0)
    }

    /// Many threads edit their own copies of a text that they share, which an immutable text and an
    /// editable text both do: every one of them clones the storage that they share.
    @Test func `editing copies of a shared text`() {
        // Given
        var editable = Typesetter(defaultAttributes: defaults)
        editable.append(String(repeating: "abc ", count: 50))

        let immutable = Typesetter(text: makeAttributedString(), defaultAttributes: defaults)
        let wrong = FailureCounter()

        // When
        for shared in [editable, immutable] {
            DispatchQueue.concurrentPerform(iterations: iterations) { index in
                var copy = shared
                copy.append("x")
                copy.setAttributes(
                    [.foregroundColor(.blue), .underline(true)],
                    inCodeUnitRange: 0 ..< 3
                )
                copy.beginEditing()
                copy.insert("y", atCodeUnitIndex: index % 10)
                copy.endEditing()

                wrong.record(copy.length == 202 && shared.length == 200 && read(copy) > 0)
            }
        }

        // Then
        #expect(wrong.value == 0)
        #expect(editable.length == 200)
        #expect(immutable.length == 200)
    }

    /// A text is edited while the threads that got a copy of it still read it, which is what
    /// handing a snapshot to a background thread does.
    @Test func `editing while snapshots are read`() {
        // Given
        var text = Typesetter(defaultAttributes: defaults)
        text.append(String(repeating: "abc ", count: 50))

        let group = DispatchGroup()
        let queue = DispatchQueue(label: "snapshots", attributes: .concurrent)
        let wrong = FailureCounter()

        // When
        for index in 0 ..< iterations {
            let snapshot = text
            let length = snapshot.length

            group.enter()
            queue.async {
                wrong.record(
                    snapshot.length == length
                        && snapshot.string.utf16.count == length
                        && read(snapshot) > 0
                )
                group.leave()
            }

            text.append(index % 2 == 0 ? "x" : "yz")
            text.setAttribute(.foregroundColor(.red), inCodeUnitRange: 0 ..< 2)
        }

        group.wait()

        // Then
        #expect(wrong.value == 0)
    }
}
