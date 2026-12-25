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

/// The suites that show views. They run one at a time, as they share the main thread and the
/// screen, so a suite that shows a view has to be in here.
@MainActor
@Suite(.serialized)
enum ViewTests {}

/// A fixture that shows a `TTextView` in a window and waits for the text to be framed. The test
/// font is the one of the demo.
@MainActor
class TTextViewFixture {
    static let typeface: Typeface = {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Demo/Fonts/NafeesWeb.ttf")
            .path

        return FontFile(path: path)!.typefaces[0]
    }()

    let window: UIWindow
    let textView: TTextView

    init() {
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.makeKeyAndVisible()

        textView = TTextView(frame: window.bounds)
        textView.typeface = TTextViewFixture.typeface
        textView.textSize = 24.0
        textView.contentInsetAdjustmentBehavior = .never
        window.addSubview(textView)
    }

    // The views are released on the main thread, wherever the test ends.
    isolated deinit {}

    func urduText(_ count: Int) -> String {
        return String(repeating: "یہ ایک لمبی کہانی کا حصہ ہے جو کئی سطروں پر پھیلی ہوئی ہے۔ ", count: count)
    }

    /// Lets the main thread do what is waiting for it. A run loop that is run by a test does not do
    /// so, as the test itself is a job of the main queue.
    func spin(_ seconds: TimeInterval = 0.05) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000.0))
    }

    /// Waits until `condition` holds, letting the main thread work and laying the view out.
    func wait(
        _ message: String,
        timeout: TimeInterval = 10.0,
        sourceLocation: SourceLocation = #_sourceLocation,
        until condition: () -> Bool
    ) async throws {
        let deadline = Date(timeIntervalSinceNow: timeout)

        while !condition() && Date() < deadline {
            textView.layoutIfNeeded()
            try await spin()
        }

        let isMet = condition()
        #expect(isMet, "Timed out waiting for \(message)", sourceLocation: sourceLocation)
    }

    /// Waits until the text is framed and its line boxes are in, which is when its lines show.
    func awaitFrame(sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await wait("the frame", sourceLocation: sourceLocation) {
            textView.textFrame != nil && textView.container.subviews.contains { $0 is LineView }
        }

        try await spin(0.2)
        textView.layoutIfNeeded()
    }

    func show(_ text: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        textView.text = text
        try await awaitFrame(sourceLocation: sourceLocation)
    }

    var lines: [ComposedLine] {
        return textView.textFrame.map { Array($0.lines) } ?? []
    }

    func center(of line: ComposedLine) -> CGPoint {
        return CGPoint(x: line.origin.x + line.width / 2.0, y: line.origin.y - line.ascent / 2.0 + line.descent / 2.0)
    }
}
