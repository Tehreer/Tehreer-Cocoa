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

extension ViewTests {
    @MainActor
    struct TLabelTests {
        private func makeLabel() -> TLabel {
            let label = TLabel(frame: CGRect(x: 0.0, y: 0.0, width: 200.0, height: 80.0))
            label.backgroundColor = .white
            label.contentMode = .center
            label.typeface = TTextViewFixture.typeface
            label.textSize = 32.0
            label.textColor = .red
            // There is room for the shadow on the right.
            label.textAlignment = .left
            label.text = "اردو"
            label.layoutIfNeeded()

            return label
        }

        /// Draws the label at one pixel per point and returns where there is more blue than red,
        /// which is where the shadow is, as the text is red.
        private func shadowBox(of label: TLabel) throws -> CGRect {
            let width = Int(label.bounds.width)
            let height = Int(label.bounds.height)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1.0
            format.preferredRange = .standard

            let image = UIGraphicsImageRenderer(
                size: label.bounds.size,
                format: format
            ).image { _ in
                UIColor.white.setFill()
                UIRectFill(label.bounds)
                label.draw(label.bounds)
            }

            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            try pixels.withUnsafeMutableBytes { (bytes) in
                let context = try #require(CGContext(
                    data: bytes.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ))
                context.draw(try #require(image.cgImage), in: label.bounds)
            }

            var box = CGRect.null
            for y in 0 ..< height {
                for x in 0 ..< width {
                    let index = (y * width + x) * 4

                    if Int(pixels[index + 2]) > Int(pixels[index]) + 60 {
                        box = box.union(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
            }

            return box
        }

        @Test func `there is no shadow by default`() throws {
            // When
            let label = makeLabel()

            // Then
            #expect(label.shadowRadius == 0.0)
            #expect(label.shadowDx == 0.0)
            #expect(label.shadowDy == 0.0)
            try #expect(shadowBox(of: label).isNull)
        }

        @Test func `the shadow is drawn as it is set`() throws {
            // Given
            let label = makeLabel()

            // When
            label.shadowRadius = 1.0
            label.shadowDx = 4.0
            label.shadowDy = 4.0
            label.shadowColor = .blue

            // Then
            #expect(label.shadowRadius == 1.0)
            #expect(label.shadowDx == 4.0)
            #expect(label.shadowDy == 4.0)
            #expect(label.shadowColor == .blue)
            try #expect(!shadowBox(of: label).isNull)
        }

        @Test func `the shadow is at its offset from the text`() throws {
            // Given
            let label = makeLabel()
            label.shadowRadius = 1.0
            label.shadowDx = 4.0
            label.shadowDy = 4.0
            label.shadowColor = .blue
            let near = try shadowBox(of: label)

            // When
            label.shadowDx = 24.0
            label.shadowDy = 14.0
            let far = try shadowBox(of: label)

            // Then
            // Positive offsets are to the right and to the bottom.
            expectClose(far.maxX - near.maxX, 20.0, within: 2.0)
            expectClose(far.maxY - near.maxY, 10.0, within: 2.0)
        }
    }
}
