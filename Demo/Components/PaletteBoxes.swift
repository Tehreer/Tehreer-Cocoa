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

/// The colors of a palette in a row of boxes.
struct PaletteBoxes: View {
    let colors: [UIColor]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(color))
                        .frame(width: 44, height: 28)

                    Text(hexString(of: color))
                        .font(.system(size: 8).monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func hexString(of color: UIColor) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

        return String(format: "%02X%02X%02X", Int(red * 255), Int(green * 255), Int(blue * 255))
    }
}

#Preview {
    PaletteBoxes(colors: [.systemRed, .systemGreen, .systemBlue, .systemYellow])
        .padding()
}
