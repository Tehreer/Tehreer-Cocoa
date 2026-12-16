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

import SwiftUI
import TehreerCocoa

/// A glyph of a typeface, drawn by Tehreer in the middle of its box.
struct GlyphThumbnail: View {
    let renderer: Renderer
    let glyphID: Int

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { graphicsContext, _ in
            guard let typeface = renderer.typeface else { return }

            renderer.foregroundColor = colorScheme == .dark ? .white : .black

            graphicsContext.withCGContext { context in
                let sizeByEm = renderer.typeSize / CGFloat(typeface.unitsPerEm)
                let fontAscent = CGFloat(typeface.ascent) * sizeByEm
                let fontDescent = CGFloat(typeface.descent) * sizeByEm
                let glyphBounds = renderer.computeInkBox(forGlyph: GlyphID(glyphID))
                let bounds = context.boundingBoxOfClipPath
                let glyphX = round((bounds.width - glyphBounds.width) / 2.0 - glyphBounds.minX)
                let glyphY = round((bounds.height - (fontAscent + fontDescent)) / 2.0 + fontAscent)

                context.interpolationQuality = .none
                context.setShouldAntialias(false)
                context.translateBy(x: glyphX, y: glyphY)
                renderer.drawGlyphs(
                    in: context,
                    glyphIDs: [GlyphID(glyphID)],
                    offsets: [.zero],
                    advances: [.zero]
                )
            }
        }
    }
}

private func makePreviewRenderer() -> Renderer {
    let renderer = Renderer()
    renderer.typeface = Fonts.typeface(Fonts.defaultText)
    renderer.typeSize = 26.0

    return renderer
}

#Preview {
    GlyphThumbnail(renderer: makePreviewRenderer(), glyphID: 7)
        .frame(width: 58, height: 42)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.red, lineWidth: 1))
        .padding()
}
