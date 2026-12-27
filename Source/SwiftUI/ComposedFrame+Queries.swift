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

/// The questions that `StyledText` and `ScrollableText` answer about the frame that they show. The
/// positions are in the coordinates of the frame, without any padding or scroll.
extension ComposedLine {
    /// How far apart two runs that touch can be because of the rounding of their edges.
    private static let edgeTolerance: CGFloat = 0.01

    /// The rectangles that the code units of a range cover in this line, in the coordinates of
    /// the frame: one for each separate piece of the line, which are more than one when the range
    /// crosses a change of direction. Runs that touch are one piece. The whitespace at the end of
    /// the line is left out, because it hangs out of the margin.
    func selectionRects(forCodeUnitRange codeUnitRange: Range<Int>) -> [CGRect] {
        let lineRange = self.codeUnitRange
        let start = max(codeUnitRange.lowerBound, lineRange.lowerBound)
        let end = min(codeUnitRange.upperBound, lineRange.upperBound)

        var rects: [CGRect] = []

        if end > start {
            let top = origin.y - ascent
            let edges = visualEdges(forCodeUnitRange: start ..< end)
            let hangingWidth = trailingWhitespaceExtent
            let isRightToLeft = paragraphLevel % 2 == 1

            // The whitespace at the end of a line hangs out of its margin, so it is not covered.
            let minX = origin.x + (isRightToLeft ? hangingWidth : 0)
            let maxX = origin.x + width - (isRightToLeft ? 0 : hangingWidth)

            for index in stride(from: 0, to: edges.count - 1, by: 2) {
                let left = max(origin.x + edges[index], minX)
                let right = min(origin.x + edges[index + 1], maxX)

                guard right > left else { continue }

                // There is a pair of edges for each glyph run, from left to right.
                if let last = rects.last, left <= last.maxX + ComposedLine.edgeTolerance {
                    rects[rects.count - 1].size.width = max(last.maxX, right) - last.minX
                } else {
                    rects.append(CGRect(x: left, y: top, width: right - left, height: height))
                }
            }
        }

        return rects
    }
}

extension ComposedFrame {
    /// The index of the first code unit of the cluster that a point hits, or `nil` if no character
    /// is there.
    func indexOfCodeUnit(at position: CGPoint) -> Int? {
        return clusterStart(forCodeUnitAt: position)
    }

    /// The rectangles that the code units of a range cover, one for each line, and one for each
    /// separate piece of a line when the range crosses a change of direction. The array is empty
    /// when the range is not in the frame.
    func selectionRects(forCodeUnitRange codeUnitRange: Range<Int>) -> [CGRect] {
        let frameRange = self.codeUnitRange

        var rects: [CGRect] = []

        if !codeUnitRange.isEmpty
            && codeUnitRange.lowerBound >= frameRange.lowerBound
            && codeUnitRange.upperBound <= frameRange.upperBound {
            for line in lines {
                rects.append(contentsOf: line.selectionRects(forCodeUnitRange: codeUnitRange))
            }
        }

        return rects
    }
}
