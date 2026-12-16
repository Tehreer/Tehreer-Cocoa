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

struct GlyphsScreen: View {
    @State private var font = Fonts.defaultText
    @State private var renderer = GlyphsScreen.makeRenderer(for: Fonts.defaultText)
    @State private var query = ""
    @State private var target: Int?

    @Environment(\.displayScale) private var displayScale

    private let columns = [GridItem(.adaptive(minimum: 72), spacing: 8)]

    private static func makeRenderer(for font: FontOption) -> Renderer {
        let renderer = Renderer()
        renderer.typeface = Fonts.typeface(font)
        renderer.typeSize = 28.0

        return renderer
    }

    var body: some View {
        let glyphCount = renderer.typeface?.glyphCount ?? 0

        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Go to glyph ID (hex)", text: $query)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(
                                Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .onSubmit { goToGlyph(proxy, glyphCount: glyphCount) }

                        Button("Go") { goToGlyph(proxy, glyphCount: glyphCount) }
                            .buttonStyle(.bordered)
                            .disabled(parsedQuery(glyphCount: glyphCount) == nil)
                    }

                    Text("All glyphs · \(glyphCount)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding()

                Divider()

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(0 ..< glyphCount, id: \.self) { glyphID in
                            NavigationLink(value: GlyphRoute(fontID: font.id, glyphID: glyphID)) {
                                VStack(spacing: 0) {
                                    GlyphThumbnail(renderer: renderer, glyphID: glyphID)
                                        .frame(height: 64)

                                    Text(hex(glyphID))
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .background(Color(.secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color(.separator), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .id(glyphID)
                        }
                    }
                    .padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .onChange(of: font) { newFont in
                renderer = Self.makeRenderer(for: newFont)
                renderer.renderScale = displayScale
                proxy.scrollTo(0, anchor: .top)
            }
        }
        .onAppear {
            renderer.renderScale = displayScale
        }
        .navigationTitle("Typeface Glyphs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Picker("Typeface", selection: $font) {
                        ForEach(Fonts.text) { option in
                            Text(option.label).tag(option)
                        }
                    }
                } label: {
                    Label("Typeface", systemImage: "textformat")
                }
            }
        }
    }

    private func parsedQuery(glyphCount: Int) -> Int? {
        let text = query.trimmingCharacters(in: .whitespaces)

        guard let glyphID = Int(text, radix: 16), glyphID >= 0, glyphID < glyphCount else {
            return nil
        }

        return glyphID
    }

    private func goToGlyph(_ proxy: ScrollViewProxy, glyphCount: Int) {
        if let glyphID = parsedQuery(glyphCount: glyphCount) {
            withAnimation {
                proxy.scrollTo(glyphID, anchor: .top)
            }
        }
    }
}

#Preview {
    NavigationStack {
        GlyphsScreen()
    }
}
