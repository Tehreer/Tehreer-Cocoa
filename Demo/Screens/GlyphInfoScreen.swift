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

struct GlyphInfoScreen: View {
    let route: GlyphRoute

    @State private var glyphID: Int
    @State private var codePoints: [Int: UInt32]?

    init(route: GlyphRoute) {
        self.route = route
        _glyphID = State(initialValue: route.glyphID)
    }

    private var typeface: Typeface? {
        return Fonts.option(withID: route.fontID).flatMap { Fonts.typeface($0) }
    }

    var body: some View {
        List {
            if let typeface {
                let last = typeface.glyphCount - 1

                Section {
                    GlyphFigure(typeface: typeface, glyphID: glyphID)
                        .padding(.vertical, 8)
                }

                Section("Metrics") {
                    Definition("Glyph ID", hex(glyphID), isMonospaced: true)
                    Definition("Unicode", unicodeText, isMonospaced: true)
                    Definition("Name", typeface.glyphName(forGlyph: GlyphID(glyphID)) ?? "None")
                    Definition("Advance", "\(Int(advance(of: typeface)))", isMonospaced: true)
                    Definition("Bounds", boundsText(of: typeface), isMonospaced: true)
                    Definition("Ascent", "\(typeface.ascent)", isMonospaced: true)
                    Definition("Descent", "\(typeface.descent)", isMonospaced: true)
                }

                Section {
                    HStack {
                        Button {
                            glyphID -= 1
                        } label: {
                            Label(
                                "Glyph \(hex(max(0, glyphID - 1)))",
                                systemImage: "arrow.backward"
                            )
                        }
                        .disabled(glyphID <= 0)

                        Spacer()

                        Button {
                            glyphID += 1
                        } label: {
                            HStack(spacing: 6) {
                                Text("Glyph \(hex(min(last, glyphID + 1)))")
                                Image(systemName: "arrow.forward")
                            }
                        }
                        .disabled(glyphID >= last)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .navigationTitle("Glyph Info")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let typeface, codePoints == nil {
                codePoints = await Task.detached { Self.readCharacterMap(of: typeface) }.value
            }
        }
    }

    private var unicodeText: String {
        guard let codePoints else {
            return "…"
        }

        return codePoints[glyphID].map { "U+" + hex(Int($0)) } ?? "None"
    }

    private func advance(of typeface: Typeface) -> CGFloat {
        return typeface.advance(
            forGlyph: GlyphID(glyphID),
            typeSize: CGFloat(typeface.unitsPerEm),
            vertical: false
        )
    }

    private func boundsText(of typeface: Typeface) -> String {
        let renderer = Renderer()
        renderer.typeface = typeface
        renderer.typeSize = CGFloat(typeface.unitsPerEm)

        let box = renderer.computeInkBox(forGlyph: GlyphID(glyphID))
        if box.isNull || box.isEmpty {
            return "Empty"
        }

        return "(\(Int(box.minX)), \(Int(-box.maxY)), \(Int(box.maxX)), \(Int(-box.minY)))"
    }

    /// A character for each glyph that the character map of a typeface reaches in the Basic
    /// Multilingual Plane.
    private static func readCharacterMap(of typeface: Typeface) -> [Int: UInt32] {
        var characters: [Int: UInt32] = [:]

        for codePoint in UInt32(0x20) ..< 0x10000 where !(0xD800 ... 0xDFFF).contains(codePoint) {
            let glyphID = Int(typeface.glyphID(forCodePoint: codePoint))
            if glyphID > 0 && characters[glyphID] == nil {
                characters[glyphID] = codePoint
            }
        }

        return characters
    }
}

#Preview {
    NavigationStack {
        GlyphInfoScreen(route: GlyphRoute(fontID: Fonts.defaultText.id, glyphID: 7))
    }
}
