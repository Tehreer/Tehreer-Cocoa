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

private let specimen = "زبان کو مختلف علامتوں اور رموز کے ذریعے لکھنے کو تحریر کہتے ہیں۔"

struct TypefaceInfoScreen: View {
    @State private var font = Fonts.defaultText

    var body: some View {
        let typeface = Fonts.typeface(font)

        List {
            Section {
                FontPicker(title: "Typeface", fonts: Fonts.text, selection: $font)
            }

            if let typeface {
                Section("Specimen") {
                    StyledText(specimen)
                        .typeface(typeface)
                        .textSize(28.0)
                        .textAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.vertical, 4)
                        .id(font.id)
                }

                Section("Names") {
                    Definition("Family", typeface.familyName)
                    Definition("Style", typeface.styleName)
                    Definition("Full name", typeface.fullName)
                }

                Section("Metrics") {
                    Definition("Units per em", "\(typeface.unitsPerEm)", isMonospaced: true)
                    Definition("Ascent", "\(typeface.ascent)", isMonospaced: true)
                    Definition("Descent", "\(typeface.descent)", isMonospaced: true)
                    Definition("Leading", "\(typeface.leading)", isMonospaced: true)
                    Definition("Glyph count", "\(typeface.glyphCount)", isMonospaced: true)
                }
            }
        }
        .navigationTitle("Typeface Information")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        TypefaceInfoScreen()
    }
}
