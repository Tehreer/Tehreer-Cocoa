//
// Copyright (C) 2026 Muhammad Tayyab Akram
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

internal import Tehreer

/// Keeps one replacement of Core for each `TextReplacement`, so that every typesetter gives Core
/// the same one. Core compares replacements by pointer, so the texts that hold the same object
/// would otherwise be different to it.
///
/// The objects are held weakly, and what was made for the ones that are gone is released when the
/// manager has grown.
final class ReplacementManager: Sendable {
    static let shared = ReplacementManager()

    // The kind is a part of the key because a `ViewAttachment` can change it.
    private struct Key: Hashable {
        let identifier: ObjectIdentifier
        let isBlock: Bool
    }

    private struct Entry {
        weak var replacement: TextReplacement?
        let trReplacement: TRReplacementRef
    }

    private struct State {
        var entries: [Key: Entry] = [:]
        var sweepCount = ReplacementManager.minimumSweepCount

        // Releases what was made for the objects that are gone. It is done each time the entries
        // double, so an insertion takes constant time on average.
        mutating func sweep() {
            for (key, entry) in entries where entry.replacement == nil {
                TRReplacementRelease(entry.trReplacement)
                entries[key] = nil
            }

            sweepCount = max(ReplacementManager.minimumSweepCount, entries.count * 2)
        }
    }

    static let minimumSweepCount = 16

    private let state = Locked(State())

    /// The number of replacements of Core that are kept.
    var count: Int {
        return state.withLock { $0.entries.count }
    }

    /// Returns the replacement of Core for a replacement, making it if it was not made yet. It is
    /// valid as long as the object is alive.
    func trReplacement(for replacement: TextReplacement) -> TRReplacementRef? {
        let isBlock = (replacement as? ViewAttachment)?.isBlock == true
        let key = Key(identifier: ObjectIdentifier(replacement), isBlock: isBlock)

        return state.withLock { (state) in
            // An object that is gone can leave its identifier to a new one.
            if let entry = state.entries[key] {
                if entry.replacement === replacement {
                    return entry.trReplacement
                }

                TRReplacementRelease(entry.trReplacement)
                state.entries[key] = nil
            }

            if state.entries.count >= state.sweepCount {
                state.sweep()
            }

            guard let trReplacement = replacement.makeTRReplacement(isBlock: isBlock) else {
                return nil
            }

            state.entries[key] = Entry(replacement: replacement, trReplacement: trReplacement)

            return trReplacement
        }
    }
}
