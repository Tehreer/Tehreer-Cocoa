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

private let previewLines = ["ABCDEFGHIJK", "LMNOPQRSTU", "VWXYZ", "0123456789"]

struct VariableFontsScreen: View {
    @State private var font = Fonts.variable[0]
    @State private var instanceIndex = 0
    @State private var paletteIndex = 0
    @State private var coordinates: [Double] = []

    @Environment(\.colorScheme) private var colorScheme

    private var instances: [Typeface] {
        return Fonts.load(font)?.typefaces ?? []
    }

    private var baseTypeface: Typeface? {
        let instances = self.instances

        return instanceIndex < instances.count ? instances[instanceIndex] : nil
    }

    private var axes: [VariationAxis] {
        return baseTypeface.map { Array($0.variationAxes) } ?? []
    }

    private var palettes: [ColorPalette] {
        return baseTypeface.map { Array($0.predefinedPalettes) } ?? []
    }

    /// The typeface of the chosen instance with the coordinates of the sliders and the colors of
    /// the palette.
    private var typeface: Typeface? {
        var typeface = baseTypeface

        if !axes.isEmpty && coordinates.count == axes.count {
            typeface = typeface?.variationInstance(forCoordinates: coordinates.map { CGFloat($0) })
        }

        let palettes = self.palettes
        if paletteIndex < palettes.count {
            typeface = typeface?.colorInstance(forColors: Array(palettes[paletteIndex].colors))
        }

        return typeface
    }

    var body: some View {
        List {
            Section {
                FontPicker(title: "Typeface", fonts: Fonts.variable, selection: $font)

                if instances.count > 1 {
                    Picker("Instance", selection: $instanceIndex) {
                        ForEach(Array(instances.enumerated()), id: \.offset) { index, instance in
                            Text(instance.styleName).tag(index)
                        }
                    }
                }

                if !palettes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Palette")
                            .font(.subheadline.weight(.medium))

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(
                                    Array(palettes.enumerated()),
                                    id: \.offset
                                ) { index, palette in
                                    Button(palette.name.isEmpty ? "\(index + 1)" : palette.name) {
                                        paletteIndex = index
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(index == paletteIndex ? .accentColor : .gray)
                                }
                            }
                        }

                        if paletteIndex < palettes.count {
                            ScrollView(.horizontal, showsIndicators: false) {
                                PaletteBoxes(colors: Array(palettes[paletteIndex].colors))
                            }
                        }
                    }
                }

                ForEach(Array(axes.enumerated()), id: \.offset) { index, axis in
                    LabeledSlider(
                        title: axis.name,
                        value: coordinateBinding(at: index),
                        range: Double(axis.minValue) ... Double(axis.maxValue)
                    )
                }
            }

            Section("Preview") {
                if let typeface {
                    VStack(alignment: .leading, spacing: 0) {
                        // Each line is its own label, since a line break has no glyph in most fonts.
                        ForEach(previewLines, id: \.self) { line in
                            StyledText(line)
                                .typeface(typeface)
                                .textSize(36.0)
                                .textAlignment(.left)
                                .textColor(colorScheme == .dark ? .white : .black)
                                .lineHeightMultiplier(1.1)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .navigationTitle("Variable Fonts")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reset() }
        .onChange(of: font) { _ in
            instanceIndex = 0
            reset()
        }
        .onChange(of: instanceIndex) { _ in reset() }
    }

    /// Takes the coordinates and the palette of the chosen instance as the start of the sliders.
    private func reset() {
        paletteIndex = 0
        coordinates = baseTypeface.map { Array($0.variationCoordinates).map { Double($0) } } ?? []
    }

    private func coordinateBinding(at index: Int) -> Binding<Double> {
        return Binding(
            get: { index < coordinates.count ? coordinates[index] : 0.0 },
            set: { newValue in
                                                                                                                                                                                                                        if index < coordinates.count {
                                                                                                                                                                                                                            coordinates[index] = newValue
                                                                                                                                                                                                                        }
                                                                                                                                                                                                                    }
        )
    }
}

#Preview {
    NavigationStack {
        VariableFontsScreen()
    }
}
