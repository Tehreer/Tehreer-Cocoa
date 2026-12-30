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

import Foundation
import SwiftUI

@available(iOS 15.0, *)
struct LazyText: View {
    @ObservedObject var manager: LazyTextManager

    let properties: TextProperties
    let coordinateSpace: CoordinateSpace
    let scrollTarget: CGFloat
    let scrollOffsetY: CGFloat?
    let onTap: ((Int?) -> Void)?
    let onLinkTap: ((URL, Range<Int>) -> Void)?
    @Binding var scrollHeight: CGFloat

    init(
        manager: LazyTextManager,
        properties: TextProperties,
        coordinateSpace: CoordinateSpace,
        scrollTarget: CGFloat,
        scrollOffsetY: CGFloat?,
        scrollHeight: Binding<CGFloat>,
        onTap: ((Int?) -> Void)?,
        onLinkTap: ((URL, Range<Int>) -> Void)?
    ) {
        self.manager = manager
        self.properties = properties
        self.coordinateSpace = coordinateSpace
        self.scrollTarget = scrollTarget
        self.scrollOffsetY = scrollOffsetY
        self.onTap = onTap
        self.onLinkTap = onLinkTap
        _scrollHeight = scrollHeight
    }

    var body: some View {
        let insets = properties.contentInsets

        ZStack(alignment: .topLeading) {
            GeometryReader { geometry in
                Color.clear
                    .preference(
                        key: ScrollOffsetKey.self,
                        value: geometry.frame(in: coordinateSpace).origin
                    )
            }
            .frame(height: 0)

            if let textFrame = manager.textFrame {
                ForEach(manager.visibleIndices, id: \.self) { index in
                    let currentLine = textFrame.lines[index]
                    let defaultRenderer = manager.renderer
                    let canvasFrame = CGRect(
                        x: .zero,
                        y: currentLine.origin.y - currentLine.ascent,
                        width: manager.layoutWidth,
                        height: currentLine.height.rounded(.up)
                    )
                    let lineBox = manager.lineBox(at: index)
                    let separatorColor = properties.separatorColor

                    ZStack(alignment: .topLeading) {
                        ForEach(
                            Array(manager.highlightRects(at: index).enumerated()),
                            id: \.offset
                        ) {
                            let highlight = $0.element

                            highlight.color
                                .frame(width: highlight.rect.width, height: highlight.rect.height)
                                .position(x: highlight.rect.midX, y: highlight.rect.midY)
                        }

                        LineCanvas(
                            currentLine,
                            asyncDrawing: true,
                            defaultRenderer: defaultRenderer,
                            canvasFrame: canvasFrame,
                            lineBox: lineBox,
                            separatorColor: separatorColor
                        )
                        .frame(width: canvasFrame.width, height: canvasFrame.height)
                        .position(x: canvasFrame.midX, y: canvasFrame.midY)
                    }
                    .offset(x: insets.leading, y: insets.top)
                }
                .frame(height: manager.contentHeight)
            }
        }
        .overlay(alignment: .topLeading) {
            // Where a `ScrollableTextProxy` asks to scroll to, which a scroll proxy brings to the top.
            VStack(spacing: .zero) {
                Color.clear
                    .frame(width: 1, height: scrollTarget)

                Color.clear
                    .frame(width: 1, height: 1)
                    .id(ScrollableText.targetID)

                Spacer(minLength: .zero)
            }
            .allowsHitTesting(false)
        }
        .overlay {
            if onTap != nil || (properties.isLinkInteractionEnabled && onLinkTap != nil) {
                TapLocator { point in
                    handleTap(at: point)
                }
            }
        }
        .onPreferenceChange(ScrollOffsetKey.self) { scrollOffset in
            manager.updateScrollOffset(scrollOffset)
        }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear {
                        manager.updateScrollWidth(geometry.size.width)
                    }
                    .onChange(of: geometry.size.width) { newValue in
                        manager.updateScrollWidth(newValue)
                    }
            }
            .frame(height: 0)
        }
        .onAppear {
            manager.setupProperties(properties)
        }
        .onChange(of: scrollOffsetY) { newOffset in
            // The scroll view reports its offset itself where the geometry preference does not.
            if let newOffset {
                manager.updateScrollOffset(CGPoint(x: .zero, y: -newOffset))
            }
        }
        .onChange(of: scrollHeight) { newHeight in
            manager.updateScrollHeight(newHeight)
        }
        .onChange(of: properties) { newProperties in
            manager.updateProperties(newProperties)
        }
    }

    private func handleTap(at point: CGPoint) {
        let codeUnitIndex = manager.codeUnitIndex(atContentPoint: point)

        if let codeUnitIndex, manager.isLinkInteractionEnabled,
           let link = manager.link(forCodeUnitAt: codeUnitIndex) {
            onLinkTap?(link.url, link.codeUnitRange)
        }

        onTap?(codeUnitIndex)
    }
}

private struct ScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGPoint = .zero

    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        value = nextValue()
    }
}
