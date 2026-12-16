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

private let defaultText = "The word مرحبا means hello"

private let lri = "\u{2066}"
private let rli = "\u{2067}"
private let pdi = "\u{2069}"

private enum Direction: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case ltr = "LTR"
    case rtl = "RTL"

    var id: String { rawValue }

    var base: BaseDirection {
        switch self {
        case .auto: return .defaultLeftToRight
        case .ltr: return .leftToRight
        case .rtl: return .rightToLeft
        }
    }
}

private struct RunInfo: Identifiable {
    let id: Int
    let range: Range<Int>
    let level: Int
    let text: String

    var isRTL: Bool { level % 2 == 1 }
}

private struct MirrorInfo: Identifiable {
    let id: Int
    let character: String
    let mirror: String
}

private struct ParagraphInfo: Identifiable {
    let id: Int
    let level: Int
    let logical: [RunInfo]
    let visual: [RunInfo]
    let mirrors: [MirrorInfo]
}

private func printable(_ text: String) -> String {
    return text.replacingOccurrences(of: "[\r\n\u{2029}]", with: "↵", options: .regularExpression)
}

private func resolve(_ text: String, direction: Direction) -> [ParagraphInfo]? {
    guard let algorithm = BidiAlgorithm(string: text) else {
        return nil
    }

    var paragraphs: [ParagraphInfo] = []
    var start = text.utf16.startIndex.utf16Offset(in: text)
    let length = text.utf16.count

    while start < length {
        guard let paragraph = algorithm.makeParagraph(
            codeUnitRange: start ..< length,
            direction: direction.base
        ) else {
            break
        }

        func info(of run: BidiRun, index: Int) -> RunInfo {
            let range = run.codeUnitRange
            let from = String.Index(utf16Offset: range.lowerBound, in: text)
            let to = String.Index(utf16Offset: range.upperBound, in: text)

            return RunInfo(
                id: index,
                range: range,
                level: Int(run.embeddingLevel),
                text: String(text[from ..< to])
            )
        }

        var logical: [RunInfo] = []
        for run in paragraph.logicalRuns {
            logical.append(info(of: run, index: logical.count + 1))
        }

        var visual: [RunInfo] = []
        var mirrors: [MirrorInfo] = []
        if let line = paragraph.makeLine(codeUnitRange: paragraph.codeUnitRange) {
            let numbers = Dictionary(uniqueKeysWithValues: logical.map { ($0.range.lowerBound, $0) })

            for run in line.visualRuns {
                visual.append(numbers[run.codeUnitRange.lowerBound] ?? info(of: run, index: 0))
            }

            for pair in line.mirroringPairs {
                mirrors.append(
                    MirrorInfo(
                        id: pair.codeUnitIndex,
                        character: String(pair.actualCodePoint),
                        mirror: String(pair.pairingCodePoint)
                    )
                )
            }
        }

        paragraphs.append(
            ParagraphInfo(
                id: paragraphs.count + 1,
                level: Int(paragraph.baseLevel),
                logical: logical,
                visual: visual,
                mirrors: mirrors
            )
        )

        start = paragraph.codeUnitRange.upperBound
    }

    return paragraphs
}

struct BidiScreen: View {
    @State private var text = defaultText
    @State private var direction = Direction.auto
    @State private var paragraphs: [ParagraphInfo]? = resolve(defaultText, direction: .auto)

    var body: some View {
        List {
            Section {
                TextEditor(text: $text)
                    .frame(minHeight: 50)

                if text.isEmpty {
                    ErrorText(message: "Please write something!")
                }

                Picker("Direction", selection: $direction) {
                    ForEach(Direction.allCases) { direction in
                        Text(direction.rawValue).tag(direction)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Input text")
            }

            if let paragraphs {
                ForEach(paragraphs) { paragraph in
                    let suffix = paragraphs.count > 1 ? " · paragraph \(paragraph.id)" : ""

                    Section("Resolved runs\(suffix) · Base \(paragraph.level) · \(paragraph.level % 2 == 1 ? "RTL" : "LTR")") {
                        ForEach(paragraph.logical) { run in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(run.range.lowerBound) – \(run.range.upperBound - 1)  ·  level \(run.level)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)

                                    Text(printable(run.text))
                                        .lineLimit(1)
                                        .frame(height: 28, alignment: .leading)
                                }

                                Spacer()

                                Text(run.isRTL ? "RTL" : "LTR")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(run.isRTL ? Color.orange : Color.accentColor)
                            }
                            .listRowInsets(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20))
                        }
                    }

                    Section("Visual order") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            visualRuns(paragraph.visual)
                        }
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                    }

                    if !paragraph.mirrors.isEmpty {
                        Section("Mirrors") {
                            ForEach(paragraph.mirrors) { mirror in
                                Definition(
                                    "Index \(mirror.id)",
                                    "\u{2018}\(mirror.character)\u{2019} → \u{2018}\(mirror.mirror)\u{2019}"
                                )
                            }
                        }
                    }
                }
            } else {
                Section {
                    ErrorText(message: "Could not resolve the text")
                }
            }
        }
        .navigationTitle("Bidirectional Algorithm")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Resolve") {
                    paragraphs = resolve(text, direction: direction)
                }
                .disabled(text.isEmpty)
            }
        }
    }

    private func visualRuns(_ runs: [RunInfo]) -> some View {
        // The runs are shown left to right, as the lines place them, with each one isolated in its
        // own direction.
        HStack(spacing: 0) {
            ForEach(runs) { run in
                let shown = run.text.replacingOccurrences(
                    of: "[\r\n\u{2029}]",
                    with: "",
                    options: .regularExpression
                )

                Text((run.isRTL ? rli : lri) + shown + pdi)
                    .padding(6)
                    .background(
                        (run.isRTL ? Color.orange : Color.accentColor).opacity(0.2),
                        in: RoundedRectangle(cornerRadius: 4)
                    )
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

#Preview {
    NavigationStack {
        BidiScreen()
    }
}
