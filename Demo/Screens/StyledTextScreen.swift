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

private let articleReference = URL(string: "https://ur.wikipedia.org/wiki/OpenType")!

private struct Link {
    let codeUnitRange: Range<Int>
    let url: URL
}

private struct Article {
    let title: String
    let text: NSAttributedString
    let links: [Link]

    init() {
        let url = Bundle.main.url(forResource: "article", withExtension: "json")!
        let json = try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let segments = json["segments"] as! [[String: Any]]

        let text = NSMutableAttributedString()
        var links: [Link] = []

        for segment in segments {
            var attributes: [NSAttributedString.Key: Any] = [:]
            let string = segment["text"] as! String

            if let color = segment["color"] as? String {
                attributes[.foregroundColor] = UIColor(hex: color)
            }
            if let href = segment["href"] as? String, let url = URL(string: href) {
                attributes[.link] = url
                links.append(Link(
                    codeUnitRange: text.length ..< text.length + string.utf16.count,
                    url: url
                ))
            }

            text.append(NSAttributedString(string: string, attributes: attributes))
        }

        self.title = json["title"] as? String ?? ""
        self.text = text
        self.links = links
    }
}

extension UIColor {
    /// A color of the form `#RRGGBB`.
    convenience init(hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0

        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255.0,
            green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

struct StyledTextScreen: View {
    private let article = Article()
    private let typeface = Fonts.typeface(Fonts.defaultText)

    @State private var pressed: Range<Int>?

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(article.title)
                        .font(.largeTitle.italic())
                        .foregroundStyle(Color.accentColor)

                    if let typeface {
                        StyledText(article.text)
                            .typeface(typeface)
                            .textSize(30.0)
                            .textColor(colorScheme == .dark ? .white : .black)
                            .textAlignment(.right)
                            .lineHeightMultiplier(1.3)
                            .highlights(pressed.map { [TextHighlight(codeUnitRange: $0)] } ?? [])
                            .highlightColor(Color.accentColor.opacity(0.18))
                            .onTouch { codeUnitIndex in
                                pressed = link(forCodeUnitAt: codeUnitIndex)?.codeUnitRange
                            }
                            .onTap { codeUnitIndex in
                                if let link = link(forCodeUnitAt: codeUnitIndex) {
                                    openURL(link.url)
                                }
                            }
                    }

                    Button {
                        openURL(articleReference)
                    } label: {
                        Text("Read the full article")
                            .italic()
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 8)
            }
        }
        .navigationTitle("Styled Text")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func link(forCodeUnitAt index: Int?) -> Link? {
        guard let index else {
            return nil
        }

        return article.links.first { $0.codeUnitRange.contains(index) }
    }
}

#Preview {
    NavigationStack {
        StyledTextScreen()
    }
}
