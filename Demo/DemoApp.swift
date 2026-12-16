//
// Copyright (C) 2025-2026 Muhammad Tayyab Akram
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

/// The screens of the demo that the home screen lists.
enum Destination: String, CaseIterable, Hashable, Identifiable {
    case bidi
    case typefaceInfo
    case glyphs
    case shaping
    case styledText
    case scrollableText
    case variableFonts
    case licenses

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bidi: return "Bidirectional Algorithm"
        case .typefaceInfo: return "Typeface Information"
        case .glyphs: return "Typeface Glyphs"
        case .shaping: return "OpenType Shaping"
        case .styledText: return "Styled Text"
        case .scrollableText: return "Scrollable Text"
        case .variableFonts: return "Variable Fonts"
        case .licenses: return "Open Source Licenses"
        }
    }

    /// The symbol in the icon tile of the row, as the rows of the Settings app have.
    var symbol: String {
        switch self {
        case .bidi: return "arrow.left.arrow.right"
        case .typefaceInfo: return "info.circle"
        case .glyphs: return "square.grid.2x2"
        case .shaping: return "textformat"
        case .styledText: return "paintbrush"
        case .scrollableText: return "text.justify"
        case .variableFonts: return "slider.horizontal.3"
        case .licenses: return "doc.text"
        }
    }

    /// The system color behind the symbol.
    var tileColor: Color {
        switch self {
        case .bidi: return .orange
        case .typefaceInfo: return .blue
        case .glyphs: return .indigo
        case .shaping: return .purple
        case .styledText: return .pink
        case .scrollableText: return .green
        case .variableFonts: return .teal
        case .licenses: return .gray
        }
    }
}

/// The screen of one glyph of a font, which the glyph grid opens.
struct GlyphRoute: Hashable {
    let fontID: String
    let glyphID: Int
}

@main
struct DemoApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeScreen()
                    .navigationDestination(for: Destination.self) { destination in
                        switch destination {
                        case .bidi: BidiScreen()
                        case .typefaceInfo: TypefaceInfoScreen()
                        case .glyphs: GlyphsScreen()
                        case .shaping: ShapingScreen()
                        case .styledText: StyledTextScreen()
                        case .scrollableText: ScrollableTextScreen()
                        case .variableFonts: VariableFontsScreen()
                        case .licenses: LicensesScreen()
                        }
                    }
                    .navigationDestination(for: GlyphRoute.self) { route in
                        GlyphInfoScreen(route: route)
                    }
            }
            .environment(\.defaultMinListRowHeight, 56)
        }
    }
}
