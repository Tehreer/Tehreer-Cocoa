//
// Copyright (C) 2025-2026 Muhammad Tayyab Akram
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

import Foundation
import UIKit

@available(iOS 15.0, *)
@MainActor
final class StyledTextManager: ObservableObject {
    let renderer = Renderer()
    private let resolver = FrameResolver()

    @Published private(set) var geometryID = UUID()
    @Published private(set) var textFrame: ComposedFrame?

    /// Changes each time the frame is made again, even if it is the same size.
    @Published private(set) var frameRevision = 0

    // What the typesetter of an attributed string was made from, as it does not give that back.
    private var typesetterInput: (text: NSAttributedString, defaultAttributes: [Attribute])?

    private var typesetter: Typesetter? {
        return resolver.typesetter
    }

    func setupProperties(_ properties: TextProperties) {
        let typesetter = updatedTypesetter(for: properties)

        properties.updateFrameResolver(resolver)
        properties.updateRenderer(renderer)

        resolver.typesetter = typesetter
        resolver.fitsVertically = true
        renderer.renderScale = UIScreen.main.scale
    }

    func updateProperties(_ properties: TextProperties) {
        setupProperties(properties)
        refreshLayout()
    }

    func refreshLayout(forSize proposedSize: CGSize? = nil) {
        if let proposedSize {
            updateTextFrame(forSize: proposedSize)
        } else {
            // Force re-layout by resetting the related properties.
            geometryID = UUID()
            textFrame = nil
            frameRevision &+= 1
        }
    }

    func determineFrameSize(for containerSize: CGSize) -> CGSize? {
        guard let typesetter else { return nil }
        guard containerSize.width > .zero && containerSize.height > .zero else { return .zero }

        resolver.frameWidth = containerSize.width
        resolver.frameHeight = containerSize.height
        resolver.fitsHorizontally = true

        let string = typesetter.string
        let resolvedFrame = resolver.makeFrame(
            characterRange: string.startIndex ..< string.endIndex
        )

        guard let resolvedFrame else { return nil }

        return CGSize(
            width: resolvedFrame.width.rounded(.up),
            height: resolvedFrame.height.rounded(.up)
        )
    }

    private func updatedTypesetter(for properties: TextProperties) -> Typesetter? {
        switch properties.textSource() {
        case .none:
            typesetterInput = nil
            return nil
        case .typesetter(let typesetter):
            typesetterInput = nil
            return typesetter
        case .attributedString(let attributedString, let defaultAttributes):
            if let typesetter = resolver.typesetter, let input = typesetterInput,
               input.text == attributedString, input.defaultAttributes == defaultAttributes {
                return typesetter
            }

            typesetterInput = (attributedString, defaultAttributes)

            return Typesetter(text: attributedString, defaultAttributes: defaultAttributes)
        }
    }

    private func updateTextFrame(forSize containerSize: CGSize) {
        guard let typesetter,
              containerSize.width > .zero && containerSize.height > .zero else {
            textFrame = nil
            frameRevision &+= 1
            return
        }

        // The frame is as wide as the view, which can be wider than the text, so that the lines are
        // aligned in all of it.
        resolver.frameWidth = containerSize.width
        resolver.frameHeight = containerSize.height
        resolver.fitsHorizontally = false

        let string = typesetter.string
        textFrame = resolver.makeFrame(
            characterRange: string.startIndex ..< string.endIndex
        )
        frameRevision &+= 1
    }
}
