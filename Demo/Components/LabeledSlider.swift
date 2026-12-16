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

/// A slider with its title and its value above it.
struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var format: (Double) -> String = { String(format: "%.1f", $0) }
    var onEditingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))

                Spacer()

                Text(format(value))
                    .font(.subheadline.monospacedDigit())
            }

            Slider(value: $value, in: range, onEditingChanged: onEditingChanged)
        }
    }
}

private struct LabeledSliderPreview: View {
    @State private var value = 36.0

    var body: some View {
        List {
            LabeledSlider(title: "Text size", value: $value, range: 10 ... 100)
        }
    }
}

#Preview {
    LabeledSliderPreview()
}
