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

import CoreGraphics
import Testing
@testable import TehreerCocoa

@MainActor
struct StyledTextManagerTests {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    @available(iOS 15.0, *)
    private func manager(textAlignment: TextAlignment) -> StyledTextManager {
        var properties = TextProperties()
        properties.string = "abc"
        properties.typeface = typeface
        properties.textSize = 20.0
        properties.textAlignment = textAlignment

        let manager = StyledTextManager()
        manager.setupProperties(properties)

        return manager
    }

    @available(iOS 15.0, *)
    @Test func `the size is that of the text in a wider container`() throws {
        // Given
        let manager = manager(textAlignment: .trailing)

        // When
        let size = try #require(
            manager.determineFrameSize(for: CGSize(width: 600.0, height: 400.0))
        )

        // Then
        #expect(size.width > 0.0 && size.width < 600.0)
        #expect(size.height > 0.0 && size.height < 400.0)
    }

    @available(iOS 15.0, *)
    @Test func `the lines are aligned in the whole width of the view`() throws {
        // Given
        let manager = manager(textAlignment: .trailing)
        let size = try #require(
            manager.determineFrameSize(for: CGSize(width: 600.0, height: 400.0))
        )

        for width in [size.width, 600.0] {
            // When
            manager.refreshLayout(forSize: CGSize(width: width, height: size.height))

            // Then
            let frame = try #require(manager.textFrame)
            #expect(frame.lines.count == 1)
            expectClose(frame.width, width, within: 0.01)
            expectClose(frame.lines[0].origin.x + frame.lines[0].width, width, within: 0.01)
        }
    }
}
