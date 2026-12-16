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

/// A term and its value in a row, as a definition list shows them.
struct Definition: View {
    let term: String
    let value: String
    var isMonospaced = false
    var isTermMonospaced = false
    var font: Font = .body

    init(
        _ term: String,
        _ value: String,
        isMonospaced: Bool = false,
        isTermMonospaced: Bool = false,
        font: Font = .body
    ) {
        self.term = term
        self.value = value
        self.isMonospaced = isMonospaced
        self.isTermMonospaced = isTermMonospaced
        self.font = font
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(term)
                .font(isTermMonospaced ? font.monospaced() : font)

            Spacer(minLength: 16)

            Text(value)
                .foregroundStyle(.secondary)
                .font(isMonospaced ? font.monospaced() : font)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

#Preview {
    List {
        Definition("Glyph ID", "0007", isMonospaced: true)
        Definition("Name", "None")
        Definition("Bounds", "(73, -173, 868, 1313)", isMonospaced: true, isTermMonospaced: true, font: .footnote)
    }
}
