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

import Foundation
import TehreerCocoa

/// A font of the demo, as the pickers show it.
struct FontOption: Identifiable, Hashable {
    let id: String
    let label: String
    let resource: String
    let fileExtension: String
    let isInBundle: Bool

    init(id: String, label: String, resource: String, isInBundle: Bool = false) {
        self.id = id
        self.label = label
        self.resource = resource
        self.fileExtension = "ttf"
        self.isInBundle = isInBundle
    }
}

/// The fonts that are bundled with the demo, and the way to load them once.
enum Fonts {
    static let text = [
        FontOption(id: "taj", label: "AlQalam Taj Nastaleeq", resource: "TajNastaleeq"),
        FontOption(id: "mehr", label: "Mehr Nastaliq Web", resource: "MehrNastaliq"),
        FontOption(id: "nafees", label: "Nafees Web Naskh", resource: "NafeesWeb")
    ]

    /// The font of the Quran screen only; it has no Latin or Urdu letters.
    static let quran = FontOption(id: "noorehuda", label: "Noorehuda", resource: "Noorehuda")

    static let variable = [
        FontOption(id: "rocher", label: "RocherColor", resource: "RocherColor", isInBundle: true),
        FontOption(
            id: "decovar",
            label: "Decovar Alpha",
            resource: "Decovar Alpha",
            isInBundle: true
        ),
        FontOption(id: "sudo", label: "Sudo", resource: "Sudo", isInBundle: true),
        FontOption(id: "league", label: "League Mono", resource: "League Mono", isInBundle: true)
    ]

    static let defaultText = text[0]

    static var all: [FontOption] {
        return text + [quran] + variable
    }

    // The files stay alive for the whole run, because every screen shares them.
    private static let lock = NSLock()
    nonisolated(unsafe) private static var files: [String: FontFile] = [:]

    static func option(withID id: String) -> FontOption? {
        return all.first { $0.id == id }
    }

    static func load(_ option: FontOption) -> FontFile? {
        lock.lock()
        defer { lock.unlock() }

        if let file = files[option.id] {
            return file
        }

        var path: String?
        if option.isInBundle {
            let directory = Bundle.main.path(forResource: "VFonts", ofType: "bundle")
            path = directory.map { "\($0)/\(option.resource).\(option.fileExtension)" }
        } else {
            path = Bundle.main.path(forResource: option.resource, ofType: option.fileExtension)
        }

        let file = path.flatMap { FontFile(path: $0) }
        files[option.id] = file

        return file
    }

    /// The first typeface of a font, which is the default instance of a variable font.
    static func typeface(_ option: FontOption) -> Typeface? {
        return load(option)?.typefaces.first
    }
}
