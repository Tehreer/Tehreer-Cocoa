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

private struct Character: Identifiable {
    let id: Int
    let codePoint: UInt32
    let shown: String
}

private struct Glyph: Identifiable {
    let id: Int
    let glyphID: Int
    let offset: CGPoint
    let advance: CGFloat
}

private struct Cluster: Identifiable {
    let id: Int
    let characters: [Character]
    let glyphs: [Glyph]
}

struct ShapingScreen: View {
    @State private var font = Fonts.defaultText
    @State private var typeSize = "2048"
    @State private var scriptTag = "arab"
    @State private var languageTag = "dflt"
    @State private var text = "زبان کو مختلف علامتوں اور رموز کے ذریعے لکھنے کو تحریر کہتے ہیں۔"
    @State private var clusters: [Cluster]?
    @State private var errorMessage: String?

    var body: some View {
        let typeface = Fonts.typeface(font)

        List {
            Section {
                FontPicker(title: "Typeface", fonts: Fonts.text, selection: $font)

                LabeledContent("Type size") {
                    TextField("2048", text: $typeSize)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Script") {
                    TextField("arab", text: $scriptTag)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Language") {
                    TextField("dflt", text: $languageTag)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(.secondary)
                }

                TextEditor(text: $text)
                    .frame(minHeight: 80)
            }

            if let errorMessage {
                Section {
                    ErrorText(message: errorMessage)
                }
            }

            if let clusters {
                Section("Shaping Info · \(clusters.count) cluster\(clusters.count == 1 ? "" : "s")") {
                    ForEach(clusters) { cluster in
                        clusterView(cluster, typeface: typeface)
                    }
                }
            }
        }
        .navigationTitle("OpenType Shaping")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Shape") {
                    shape(with: typeface)
                }
                .disabled(typeface == nil || text.isEmpty)
            }
        }
        .onAppear {
            if clusters == nil && errorMessage == nil {
                shape(with: typeface)
            }
        }
        .onChange(of: font) { newFont in
            shape(with: Fonts.typeface(newFont))
        }
    }

    @ViewBuilder
    private func clusterView(_ cluster: Cluster, typeface: Typeface?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Cluster \(cluster.id + 1)")
                .font(.subheadline.weight(.semibold))

            ForEach(Array(cluster.characters.enumerated()), id: \.offset) { index, character in
                Definition(
                    index == 0 ? "Character" : "...",
                    "U+" + hex(Int(character.codePoint)) + "  " + character.shown,
                    isMonospaced: true,
                    isTermMonospaced: true,
                    font: .footnote
                )
            }

            ForEach(cluster.glyphs) { glyph in
                HStack {
                    Definition(
                        "Glyph",
                        "0x" + hex(glyph.glyphID),
                        isMonospaced: true,
                        isTermMonospaced: true,
                        font: .footnote
                    )

                    if let typeface {
                        GlyphThumbnail(renderer: Self.thumbnailRenderer(for: typeface), glyphID: glyph.glyphID)
                            .frame(width: 58, height: 42)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color.red, lineWidth: 1)
                            )
                    }
                }
                Definition(
                    "Offset",
                    "(\(Int(glyph.offset.x + 0.5)), \(Int(glyph.offset.y + 0.5)))",
                    isMonospaced: true,
                    isTermMonospaced: true,
                    font: .footnote
                )
                Definition(
                    "Advance",
                    "\(Int(glyph.advance + 0.5))",
                    isMonospaced: true,
                    isTermMonospaced: true,
                    font: .footnote
                )
            }
        }
        .padding(.vertical, 4)
    }

    private static func thumbnailRenderer(for typeface: Typeface) -> Renderer {
        let renderer = Renderer()
        renderer.typeface = typeface
        renderer.typeSize = 26.0

        return renderer
    }

    private func shape(with typeface: Typeface?) {
        clusters = nil
        errorMessage = nil

        guard let typeface else { return }
        guard let size = Int(typeSize), size > 0 else {
            errorMessage = "Could not shape the text: enter a valid type size"
            return
        }
        guard let script = SFNTTag(string: scriptTag) else {
            errorMessage = "Could not shape the text: enter a valid script tag"
            return
        }
        guard let language = SFNTTag(string: languageTag) else {
            errorMessage = "Could not shape the text: enter a valid language tag"
            return
        }

        let engine = ShapingEngine()
        engine.typeface = typeface
        engine.typeSize = CGFloat(size)
        engine.scriptTag = script
        engine.languageTag = language
        engine.writingDirection = ShapingEngine.defaultDirectionForScript(script)

        let result = engine.shape(string: text, characterRange: text.startIndex ..< text.endIndex)
        let clusterMap = result.clusterMap
        let glyphIDs = result.glyphIDs
        let glyphOffsets = result.glyphOffsets
        let glyphAdvances = result.glyphAdvances

        let units = Array(text.utf16)
        let starts = Array(Set((0 ..< clusterMap.count).map { clusterMap[$0] })).sorted()
        var details: [Cluster] = []
        var index = 0

        while index < clusterMap.count {
            let glyphStart = clusterMap[index]
            var end = index
            while end < clusterMap.count && clusterMap[end] == glyphStart {
                end += 1
            }

            let position = starts.firstIndex(of: glyphStart) ?? 0
            let glyphEnd = position + 1 < starts.count ? starts[position + 1] : glyphIDs.count

            let segment = String(decoding: units[index ..< end], as: UTF16.self)
            let characters = segment.unicodeScalars.enumerated().map {
                Character(id: $0.offset, codePoint: $0.element.value, shown: describe($0.element))
            }
            let glyphs = (glyphStart ..< glyphEnd).map {
                Glyph(
                    id: $0,
                    glyphID: Int(glyphIDs[$0]),
                    offset: glyphOffsets[$0],
                    advance: glyphAdvances[$0]
                )
            }

            details.append(Cluster(id: details.count, characters: characters, glyphs: glyphs))
            index = end
        }

        clusters = details
    }

    private func describe(_ scalar: Unicode.Scalar) -> String {
        switch scalar.value {
        case 0x20: return "\u{2423}"
        case 0 ..< 0x20, 0x2029: return "\u{21B5}"
        default: return String(scalar)
        }
    }
}

#Preview {
    NavigationStack {
        ShapingScreen()
    }
}
