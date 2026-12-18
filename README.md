# Tehreer-Cocoa
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)
[![Build](https://github.com/Tehreer/Tehreer-Cocoa/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Tehreer/Tehreer-Cocoa/actions/workflows/ci.yml)

Tehreer-Cocoa is a text engine for iOS that gives you full control over text, from the font file to the glyphs on the screen, with views for UIKit and components for SwiftUI.

* Font loading, with variable fonts, color palettes and bitmap strikes
* OpenType shaping and the Unicode Bidirectional Algorithm, so Arabic, Urdu Nastaliq and Latin can share a paragraph
* Typesetting of attributed text into lines and frames, with Unicode line breaking
* Text and glyph rendering through a shared glyph cache

It is built on [Tehreer Core](https://github.com/Tehreer/Tehreer-Core), a portable text engine written in plain C that runs the same way on every major operating system. The library reaches Core through its C API, which is where the work is done, and adds the Swift API, the UIKit views and the SwiftUI components. Core itself stands on [FreeType](https://www.freetype.org), [HarfBuzz](https://github.com/harfbuzz/harfbuzz), [SheenBidi](https://github.com/Tehreer/SheenBidi) and [libunibreak](https://github.com/adah1972/libunibreak).

## Screenshots
<img src="./Screenshots/001.png" width="170"> <img src="./Screenshots/002.png" width="170"> <img src="./Screenshots/003.png" width="170"> <img src="./Screenshots/004.png" width="170"> <img src="./Screenshots/005.png" width="170"> <img src="./Screenshots/006.png" width="170"> <img src="./Screenshots/007.png" width="170"> <img src="./Screenshots/008.png" width="170">

## Requirements
* iOS 12 or higher
* iOS 15 or higher, only if you use the SwiftUI components `StyledText` and `ScrollableText`

## Installation
This version has not been published yet, so the library has to be built from source. The repository uses a Git submodule for the core, so clone it recursively:

```
git clone --recursive https://github.com/Tehreer/Tehreer-Cocoa.git
```

Then add the cloned folder to your Xcode project as a local Swift package (File > Add Package Dependencies > Add Local...) and link the `TehreerCocoa` library to your app target. The package needs Xcode 26 or higher (Swift 6.2).

## Usage
Load a font file, take its typeface and show text with the SwiftUI components. They shape the text with OpenType and break it into lines with the Unicode algorithms, so complex scripts such as Arabic and Urdu just work.

```swift
import SwiftUI
import TehreerCocoa

struct ContentView: View {
    private let typeface = FontFile(path: Bundle.main.path(forResource: "MyFont", ofType: "ttf")!)?
        .typefaces.first

    var body: some View {
        VStack {
            // Text that is as large as its lines.
            StyledText("زبان کو مختلف علامتوں اور رموز کے ذریعے لکھنے کو تحریر کہتے ہیں۔")
                .typeface(typeface)
                .textSize(24)

            // Long text that scrolls and lays out only the lines that are on the screen.
            ScrollableText(longText)
                .typeface(typeface)
                .textSize(24)
        }
    }
}
```

`StyledText` and `ScrollableText` also take an `NSAttributedString` or a `Typesetter`, so you can use the colors, links and sizes of your own attributes, or lay out the text yourself with `Typesetter` and `ComposedFrame`. Both can highlight ranges of the text and react to taps, and `ScrollableTextReader` gives a proxy to scroll a `ScrollableText` to an offset or to a code unit.

## Demo
The `Demo` project is a SwiftUI app for iOS 16 or higher that shows the bidirectional algorithm, typeface information and glyphs, OpenType shaping, styled and scrollable text, and variable fonts with their color palettes. Open `Demo/Demo.xcodeproj`, select the `TehreerDemo` scheme and run it.

## License
```
Copyright (C) 2019-2026 Muhammad Tayyab Akram

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

  http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
```
