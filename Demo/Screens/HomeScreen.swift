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

struct HomeScreen: View {
    private let sections: [(title: String?, items: [Destination])] = [
        ("Unicode", [.bidi]),
        ("Fonts", [.typefaceInfo, .glyphs, .shaping, .variableFonts]),
        ("Text", [.styledText, .scrollableText]),
        (nil, [.licenses])
    ]

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    if let typeface = Fonts.typeface(Fonts.defaultText) {
                        StyledText("تحریر")
                            .typeface(typeface)
                            .textSize(44.0)
                            .textColor(.accentColor)
                            .textAlignment(.center)
                            .frame(height: 56)
                    }

                    Text("A text engine for bidi, shaping, glyphs and variable fonts.")
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 20)
            }

            ForEach(sections, id: \.items) { section in
                Section {
                    ForEach(section.items) { destination in
                        NavigationLink(value: destination) {
                            Label {
                                Text(destination.title)
                            } icon: {
                                Image(systemName: destination.symbol)
                                    .font(.system(size: 15))
                                    .foregroundStyle(.white)
                                    .frame(width: 29, height: 29)
                                    .background(
                                        destination.tileColor,
                                        in: RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                    )
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Tehreer")
        .navigationBarTitleDisplayMode(.large)
    }
}

#Preview {
    NavigationStack {
        HomeScreen()
    }
}
