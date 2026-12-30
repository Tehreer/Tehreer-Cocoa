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

import CoreGraphics
import Foundation
import SwiftUI

enum ScrollableTextCommand {
    case offset(CGFloat, isAnimated: Bool)
    case codeUnit(Int, isAnimated: Bool)
}

/// The line between a proxy and the `ScrollableText` that it scrolls. A command that comes before
/// the text is there waits for it.
@MainActor
final class ScrollableTextChannel {
    private var pending: [ScrollableTextCommand] = []

    var handler: ((ScrollableTextCommand) -> Void)? {
        didSet {
            if let handler {
                let commands = pending
                pending = []
                commands.forEach(handler)
            }
        }
    }

    func send(_ command: ScrollableTextCommand) {
        if let handler {
            handler(command)
        } else {
            pending.append(command)
        }
    }
}

@available(iOS 15.0, *)
private struct ScrollableTextChannelKey: EnvironmentKey {
    static let defaultValue: ScrollableTextChannel? = nil
}

@available(iOS 15.0, *)
extension EnvironmentValues {
    var scrollableTextChannel: ScrollableTextChannel? {
        get { self[ScrollableTextChannelKey.self] }
        set { self[ScrollableTextChannelKey.self] = newValue }
    }
}

/// A value that scrolls the `ScrollableText` inside a `ScrollableTextReader`, as a
/// `ScrollViewProxy` scrolls its scroll view. It only sends commands, so using it never redraws
/// the view that holds it.
@available(iOS 15.0, *)
@MainActor
public struct ScrollableTextProxy {
    let channel: ScrollableTextChannel

    /// Scrolls to a distance from the top of the text, limited to what the text allows.
    ///
    /// - Parameters:
    ///   - offset: The distance in points.
    ///   - animated: Whether to scroll smoothly.
    public func scrollTo(offset: CGFloat, animated: Bool = false) {
        precondition(offset.isFinite, "Offset: \(offset)")

        channel.send(.offset(max(offset, .zero), isAnimated: animated))
    }

    /// Scrolls so that the line that has the specified code unit is at the top of the view. If the
    /// text is not laid out yet, it scrolls when it is. An index that is not in the text does
    /// nothing.
    ///
    /// - Parameters:
    ///   - index: The index of a UTF-16 code unit in the text.
    ///   - animated: Whether to scroll smoothly.
    public func scrollTo(codeUnitAt index: Int, animated: Bool = false) {
        channel.send(.codeUnit(index, isAnimated: animated))
    }
}

/// A view that gives a proxy for scrolling the `ScrollableText` in its content, like
/// `ScrollViewReader` does for a scroll view.
///
/// ```swift
/// ScrollableTextReader { proxy in
///     ScrollableText(text)
///         .toolbar {
///             Button("Verse 50") { proxy.scrollTo(codeUnitAt: 4_000, animated: true) }
///         }
/// }
/// ```
@available(iOS 15.0, *)
public struct ScrollableTextReader<Content: View>: View {
    @State private var channel = ScrollableTextChannel()

    private let content: (ScrollableTextProxy) -> Content

    public init(@ViewBuilder content: @escaping (ScrollableTextProxy) -> Content) {
        self.content = content
    }

    public var body: some View {
        content(ScrollableTextProxy(channel: channel))
            .environment(\.scrollableTextChannel, channel)
    }
}
