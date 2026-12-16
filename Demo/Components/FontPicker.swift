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

/// A picker of the fonts that are bundled with the demo.
struct FontPicker: View {
    let title: String
    let fonts: [FontOption]
    @Binding var selection: FontOption

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(fonts) { font in
                Text(font.label).tag(font)
            }
        }
    }
}

private struct FontPickerPreview: View {
    @State private var font = Fonts.defaultText

    var body: some View {
        List {
            FontPicker(title: "Typeface", fonts: Fonts.text, selection: $font)
        }
    }
}

#Preview {
    FontPickerPreview()
}
