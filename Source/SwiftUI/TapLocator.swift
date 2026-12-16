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
import UIKit

/// A transparent view that reports the location of the taps in its own coordinates. It uses a
/// gesture recognizer that lets the touches through, so a scroll view around it keeps scrolling.
@available(iOS 15.0, *)
struct TapLocator: UIViewRepresentable {
    let onTap: (CGPoint) -> Void
    var onTouch: ((CGPoint?) -> Void)?

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear

        let recognizer = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        recognizer.cancelsTouchesInView = false
        view.addGestureRecognizer(recognizer)

        // A press that lasts no time at all tells when a finger goes down and when it goes away,
        // which a tap reports only after the finger is up.
        let press = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePress(_:))
        )
        press.minimumPressDuration = 0.0
        press.cancelsTouchesInView = false
        press.delegate = context.coordinator
        view.addGestureRecognizer(press)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onTouch = onTouch
    }

    func makeCoordinator() -> Coordinator {
        return Coordinator(onTap: onTap, onTouch: onTouch)
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onTap: (CGPoint) -> Void
        var onTouch: ((CGPoint?) -> Void)?

        init(onTap: @escaping (CGPoint) -> Void, onTouch: ((CGPoint?) -> Void)?) {
            self.onTap = onTap
            self.onTouch = onTouch
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            onTap(recognizer.location(in: recognizer.view))
        }

        @objc func handlePress(_ recognizer: UILongPressGestureRecognizer) {
            switch recognizer.state {
            case .began:
                onTouch?(recognizer.location(in: recognizer.view))
            case .ended, .cancelled, .failed:
                onTouch?(nil)
            default:
                break
            }
        }

        nonisolated func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            return true
        }
    }
}
