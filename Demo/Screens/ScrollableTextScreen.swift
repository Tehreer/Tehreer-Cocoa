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

private let minTextSize = 24.0
private let maxTextSize = 64.0
private let defaultTextSize = 36.0

private struct Surah {
    let text: NSAttributedString
    let codeUnitRanges: [Range<Int>]

    /// The verses one after another: a line break after the first verse and two spaces after the
    /// others, with the colors of their words applied in order.
    init() {
        let url = Bundle.main.url(forResource: "AlKahf", withExtension: "json")!
        let ayahs = try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [[String: Any]]

        let surah = NSMutableAttributedString()
        var codeUnitRanges: [Range<Int>] = []

        for (index, ayah) in ayahs.enumerated() {
            let offset = surah.length
            let string = ayah["text"] as! String
            surah.append(NSAttributedString(string: string))
            codeUnitRanges.append(offset ..< surah.length)

            for attribute in ayah["attributes"] as! [[String: Any]] {
                let start = attribute["start"] as! Int
                let end = attribute["end"] as! Int
                let color = UIColor(hex: "#" + (attribute["color"] as! String))

                surah.addAttribute(
                    .foregroundColor,
                    value: color,
                    range: NSRange(location: offset + start, length: end - start)
                )
            }

            surah.append(NSAttributedString(string: index == 0 ? "\n" : "  "))
        }

        self.text = surah
        self.codeUnitRanges = codeUnitRanges
    }
}

struct ScrollableTextScreen: View {
    private let surah = Surah()
    private let typeface = Fonts.typeface(Fonts.quran)

    @State private var size = defaultTextSize
    @State private var applied = defaultTextSize
    @State private var selected: Int?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollableTextReader { proxy in
            content(proxy)
        }
    }

    private func content(_ proxy: ScrollableTextProxy) -> some View {
        VStack(spacing: 0) {
            // The verse is deselected when the slider is grabbed, and the text is resized when it
            // is released.
            LabeledSlider(
                title: "Text size",
                value: $size,
                range: minTextSize ... maxTextSize,
                format: { "\(Int($0)) pt" },
                onEditingChanged: { isEditing in
                    if isEditing {
                        selected = nil
                    } else {
                        applied = size
                    }
                }
            )
            .padding()

            Divider()

            if let typeface {
                ScrollableText(surah.text)
                    .typeface(typeface)
                    .textSize(applied)
                    .textAlignment(.center)
                    .textColor(colorScheme == .dark ? .white : .black)
                    .lineHeightMultiplier(0.8)
                    .justificationEnabled(true)
                    .separatorColor(Color(.separator))
                    .contentPadding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .highlights(highlights)
                    .highlightColor(Color.accentColor.opacity(0.3))
                    .onTap { codeUnitIndex in
                        let verse = codeUnitIndex.flatMap { index in
                            surah.codeUnitRanges.firstIndex { $0.contains(index) }
                        }

                        selected = (verse == nil || verse == selected) ? nil : verse
                    }
                    .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
            }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Scrollable Text")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu("Go to") {
                    ForEach([1, 25, 50, 75, 100], id: \.self) { verse in
                        Button("Verse \(verse)") {
                            proxy.scrollTo(
                                codeUnitAt: surah.codeUnitRanges[verse].lowerBound,
                                animated: true
                            )
                        }
                    }
                }
            }
        }
    }

    private var highlights: [TextHighlight] {
        return selected.map { [TextHighlight(codeUnitRange: surah.codeUnitRanges[$0])] } ?? []
    }
}

#Preview {
    NavigationStack {
        ScrollableTextScreen()
    }
}
