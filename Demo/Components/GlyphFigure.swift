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

/// The outline of a glyph against the ascent, baseline and descent lines of its font, between the
/// origin and the advance, with the box of its ink. The figure is laid out in the units of a 400 by
/// 300 box and scaled to fit the width, as the one of the Android demo is.
struct GlyphFigure: View {
    let typeface: Typeface
    let glyphID: Int

    private let boxWidth: CGFloat = 400.0
    private let boxHeight: CGFloat = 300.0
    private let ascentY: CGFloat = 50.0
    private let descentY: CGFloat = 240.0
    private let originX: CGFloat = 70.0
    private let side: CGFloat = 70.0

    var body: some View {
        let emSize = CGFloat(typeface.unitsPerEm)
        let ascent = CGFloat(typeface.ascent)
        let descent = CGFloat(typeface.descent)
        let advanceUnits = typeface.advance(forGlyph: GlyphID(glyphID), typeSize: emSize, vertical: false)
        let glyphPath = typeface.path(forGlyph: GlyphID(glyphID), typeSize: emSize, transform: .identity)

        let renderer = Renderer()
        let _ = renderer.typeface = typeface
        let _ = renderer.typeSize = emSize
        let box = renderer.computeInkBox(forGlyph: GlyphID(glyphID))
        let isEmpty = box.isNull || box.isEmpty

        Canvas { context, size in
            let unit = (descentY - ascentY) / (ascent + descent)
            let advance = advanceUnits * unit
            let left = isEmpty ? 0.0 : box.minX
            let right = isEmpty ? 0.0 : box.maxX
            let originX = max(self.originX, self.originX - left * unit)
            let width = max(boxWidth, originX + max(advance, right * unit) + side)
            let scale = min(size.width / width, size.height / boxHeight)
            let shift = (size.width - width * scale) / 2.0
            let baseline = (ascentY + ascent * unit) * scale
            let x = { (value: CGFloat) in shift + value * scale }
            let lineColor = Color(.separator)

            func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ color: Color, _ width: CGFloat) {
                var path = Path()
                path.move(to: CGPoint(x: x0, y: y0))
                path.addLine(to: CGPoint(x: x1, y: y1))
                context.stroke(path, with: .color(color), lineWidth: width)
            }

            line(x(originX), 10 * scale, x(originX), 290 * scale, lineColor, 1.5)
            line(x(originX + advance), 10 * scale, x(originX + advance), 290 * scale, lineColor, 1.5)
            line(x(0), ascentY * scale, x(width), ascentY * scale, lineColor, 1.5)
            line(x(0), descentY * scale, x(width), descentY * scale, lineColor, 1.5)
            line(x(0), baseline, x(width), baseline, .accentColor, 2.5)

            if let glyphPath {
                let transform = CGAffineTransform(translationX: x(originX), y: baseline)
                    .scaledBy(x: unit * scale, y: unit * scale)
                let shape = Path(glyphPath).applying(transform)

                context.fill(shape, with: .color(Color.accentColor.opacity(0.2)))
                context.stroke(shape, with: .color(.primary), lineWidth: 1.0)
            }

            if !isEmpty {
                let rect = CGRect(
                    x: x(originX + box.minX * unit),
                    y: baseline + box.minY * unit * scale,
                    width: box.width * unit * scale,
                    height: box.height * unit * scale
                )
                context.stroke(Path(rect), with: .color(.red), lineWidth: 1.5)
            }

            let origin = CGRect(x: x(originX) - 6, y: baseline - 6, width: 12, height: 12)
            context.fill(Path(ellipseIn: origin), with: .color(Color(.systemBackground)))
            context.stroke(Path(ellipseIn: origin), with: .color(.primary), lineWidth: 2.0)

            func tag(_ title: String, _ color: Color, at point: CGPoint, anchor: UnitPoint = .topLeading) {
                context.draw(
                    Text(title).font(.caption2).foregroundColor(color),
                    at: point,
                    anchor: anchor
                )
            }

            tag("Advance", .secondary, at: CGPoint(x: x(originX + advance) + 4, y: 6 * scale))
            tag("Ascent", .secondary, at: CGPoint(x: x(0) + 4, y: ascentY * scale), anchor: .bottomLeading)
            tag("Descent", .secondary, at: CGPoint(x: x(0) + 4, y: descentY * scale + 3))

            if !isEmpty {
                tag(
                    "Bounds",
                    .red,
                    at: CGPoint(
                        x: x(originX + box.maxX * unit) + 4,
                        y: baseline + box.minY * unit * scale - 3
                    ),
                    anchor: .bottomLeading
                )
            }
        }
        .aspectRatio(boxWidth / boxHeight, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    List {
        if let typeface = Fonts.typeface(Fonts.defaultText) {
            GlyphFigure(typeface: typeface, glyphID: 7)
        }
    }
}
