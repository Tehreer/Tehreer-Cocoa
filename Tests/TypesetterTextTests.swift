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

import XCTest
@testable import TehreerCocoa

/// Tests of the text of Core, which is made from attributed strings and can be edited.
final class TypesetterTextTests: XCTestCase {
    private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

    func testPlainText() {
        let text = Typesetter(string: "abc", defaultAttributes: [])

        XCTAssertEqual(text.length, 3)
        XCTAssertEqual(text.string, "abc")
        XCTAssertEqual(text.string(in: 1 ..< 3), "bc")
        XCTAssertNil(text.string(in: 2 ..< 5))
    }

    func testAttributes() throws {
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttributes(
            [.typeface: typeface, .typeSize: CGFloat(20.0)],
            range: NSRange(location: 0, length: 6)
        )
        source.addAttributes(
            [.foregroundColor: UIColor.red, .underlineStyle: 1, .fontFeatures: [SFNTTag("liga"): 0]],
            range: NSRange(location: 3, length: 3)
        )

        let text = Typesetter(text: source, defaultAttributes: [])

        let first = try XCTUnwrap(text.attributes(at: 0))
        XCTAssertEqual(first.length, 3)
        XCTAssertEqual(text.attribute(.typeface, at: 0), .typeface(typeface))
        XCTAssertEqual(text.attribute(.typeSize, at: 0), .typeSize(20.0))
        XCTAssertNil(text.attribute(.foregroundColor, at: 0))

        let second = try XCTUnwrap(text.attributes(at: 3))
        XCTAssertEqual(second.length, 3)
        XCTAssertEqual(text.attribute(.foregroundColor, at: 3), .foregroundColor(.red))
        XCTAssertEqual(text.attribute(.underline, at: 3), .underline(true))
        XCTAssertEqual(text.attribute(.fontFeatures, at: 3), .fontFeatures([SFNTTag("liga"): 0]))

        XCTAssertNil(text.attributes(at: 6))
        XCTAssertNil(text.attribute(.typeSize, at: 6))

        // It is converted back with the keys that it came with.
        let result = text.attributedString
        XCTAssertEqual(result.string, "abcabc")
        XCTAssertEqual(result.attribute(.typeSize, at: 0, effectiveRange: nil) as? CGFloat, 20.0)
        XCTAssertEqual(result.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? UIColor, .red)
        XCTAssertEqual(result.attribute(.underlineStyle, at: 3, effectiveRange: nil) as? Int, 1)
    }

    func testEveryAttributeIsReadBackAsItWasSet() {
        final class Box: TextReplacement {
            var ascent: CGFloat { 10.0 }
            var descent: CGFloat { 2.0 }
            var leading: CGFloat { 0.0 }
            var width: CGFloat { 30.0 }
            func draw(in context: CGContext) { }
        }

        let attributes: [Attribute] = [
            .typeface(typeface), .typeSize(12.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0),
            .obliqueness(0.25), .replacement(Box()), .foregroundColor(.red), .backgroundColor(.blue),
            .underline(true), .strikethrough(true), .decorationColor(.green),
            .language(SFNTTag("URD ")), .fontFeatures([SFNTTag("liga"): 0]),
            .link(URL(string: "https://example.com")!), .textAlignment(.trailing),
            .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0), .firstIndentLineCount(2),
            .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0), .lineHeightMultiple(1.25),
            .minimumLineHeight(9.0), .maximumLineHeight(90.0), .lineSpacing(10.0)
        ]
        XCTAssertEqual(attributes.map { $0.name }, Attribute.Name.allCases)

        for attribute in attributes {
            var text = Typesetter(defaultAttributes: [])
            text.append("abc")

            XCTAssertNil(text.attribute(attribute.name, at: 1), "\(attribute.name)")
            XCTAssertTrue(text.setAttribute(attribute, in: 0 ..< 3), "\(attribute.name)")
            XCTAssertEqual(text.attribute(attribute.name, at: 1), attribute, "\(attribute.name)")
            XCTAssertTrue(text.removeAttribute(attribute.name, in: 0 ..< 3), "\(attribute.name)")
            XCTAssertNil(text.attribute(attribute.name, at: 1), "\(attribute.name)")

            XCTAssertFalse(text.setAttribute(attribute, in: 0 ..< 9), "\(attribute.name)")
        }
    }

    func testAFalseDecorationSwitchesOffADefaultOne() {
        var text = Typesetter(
            string: "abc abc",
            defaultAttributes: [.typeface(typeface), .underline(true), .strikethrough(true)]
        )

        func runs() -> [GlyphRun] {
            return text.makeSimpleLine(codeUnitRange: 0 ..< text.length).runs.map { $0 }
        }

        XCTAssertTrue(text.setAttribute(.underline(false), in: 4 ..< 7))
        XCTAssertEqual(text.attribute(.underline, at: 4), .underline(false))
        XCTAssertEqual(runs().map { $0.hasUnderline }, [true, false])
        XCTAssertEqual(runs().map { $0.hasStrikethrough }, [true, true])

        // Without the attribute, the default one applies again.
        XCTAssertTrue(text.removeAttribute(.underline, in: 4 ..< 7))
        XCTAssertNil(text.attribute(.underline, at: 4))
        XCTAssertFalse(runs().contains { !$0.hasUnderline })
    }

    func testADefaultAttributeActsAsOneThatIsSetOnTheWholeText() throws {
        let attributes: [Attribute] = [
            .typeSize(24.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0), .obliqueness(0.25),
            .foregroundColor(.red), .backgroundColor(.blue), .underline(true), .strikethrough(true),
            .decorationColor(.green), .language(SFNTTag("URD ")), .fontFeatures([SFNTTag("liga"): 0]),
            .link(try XCTUnwrap(URL(string: "https://example.com/a-long-path"))),
            .textAlignment(.center), .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0),
            .firstIndentLineCount(2), .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0),
            .lineHeightMultiple(1.25), .minimumLineHeight(90.0), .maximumLineHeight(9.0),
            .lineSpacing(10.0)
        ]
        // The typeface is a default in every text here, and a replacement is not used as one.
        XCTAssertEqual(
            attributes.map { $0.name },
            Attribute.Name.allCases.filter { $0 != .typeface && $0 != .replacement }
        )

        func frame(_ typesetter: Typesetter) -> ComposedFrame? {
            let resolver = FrameResolver()
            resolver.typesetter = typesetter
            resolver.frameWidth = 100.0
            resolver.frameHeight = 2000.0

            return resolver.makeFrame(codeUnitRange: 0 ..< typesetter.length)
        }

        let string = "abc abc abc abc abc abc\nabc abc"

        for attribute in attributes {
            let plain = Typesetter(string: string, defaultAttributes: [.typeface(typeface)])
            let defaulted = Typesetter(string: string, defaultAttributes: [.typeface(typeface), attribute])
            var whole = plain
            XCTAssertTrue(whole.setAttribute(attribute, in: 0 ..< whole.length), "\(attribute.name)")

            XCTAssertNotEqual(defaulted, plain, "\(attribute.name)")
            XCTAssertNil(defaulted.attribute(attribute.name, at: 0), "\(attribute.name)")
            XCTAssertEqual(try XCTUnwrap(frame(defaulted)), frame(whole), "\(attribute.name)")
        }
    }

    func testRunsTellTheirObliqueness() {
        let defaults: [Attribute] = [.typeface(typeface)]
        let upright = Typesetter(string: "abc", defaultAttributes: defaults)
        var slanted = upright
        slanted.setAttribute(.obliqueness(0.25), in: 0 ..< 3)

        let line = slanted.makeSimpleLine(codeUnitRange: 0 ..< 3)

        XCTAssertEqual(line.runs.first?.obliqueness, 0.25)
        XCTAssertNotEqual(line, upright.makeSimpleLine(codeUnitRange: 0 ..< 3))
    }

    func testRunsAreSplitByALinkAndTellIt() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/a-long-path"))
        let other = try XCTUnwrap(URL(string: "https://example.com/another-path"))
        let plain = Typesetter(string: "abcabc", defaultAttributes: [.typeface(typeface)])

        func line(linking address: URL) -> ComposedLine {
            var text = plain
            text.setAttribute(.link(address), in: 3 ..< 6)
            return text.makeSimpleLine(codeUnitRange: 0 ..< 6)
        }

        let runs = line(linking: url).runs

        XCTAssertEqual(runs.map { $0.codeUnitRange }, [0 ..< 3, 3 ..< 6])
        XCTAssertEqual(runs.map { $0.link }, [nil, url])
        XCTAssertEqual(line(linking: url), line(linking: url))
        XCTAssertNotEqual(line(linking: url), line(linking: other))

        let defaulted = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .link(url)])

        XCTAssertEqual(defaulted.makeSimpleLine(codeUnitRange: 0 ..< 3).runs.first?.link, url)
    }

    func testEveryAttributeThatShowsTellsFramesApart() throws {
        final class Box: TextReplacement {
            var ascent: CGFloat { 10.0 }
            var descent: CGFloat { 2.0 }
            var leading: CGFloat { 0.0 }
            var width: CGFloat { 30.0 }
            func draw(in context: CGContext) { }
        }

        let another = try XCTUnwrap(FontFile(path: TestFonts.path("Roboto-Variable.abc.ttf"))).typefaces[0]
        let url = try XCTUnwrap(URL(string: "https://example.com/a-long-path"))
        let otherURL = try XCTUnwrap(URL(string: "https://example.com/another-path"))

        // A value that shows, with what it needs to show. A new attribute does not build until it
        // is here. The language and the font features show as other glyphs, which these fonts lack.
        func change(of name: Attribute.Name) -> (base: [Attribute], changed: Attribute)? {
            switch name {
            case .typeface: return ([], .typeface(another))
            case .typeSize: return ([], .typeSize(24.0))
            case .scaleX: return ([], .scaleX(1.5))
            case .scaleY: return ([], .scaleY(2.0))
            case .baselineOffset: return ([], .baselineOffset(3.0))
            case .obliqueness: return ([], .obliqueness(0.25))
            case .replacement: return ([], .replacement(Box()))
            case .foregroundColor: return ([], .foregroundColor(.red))
            case .backgroundColor: return ([], .backgroundColor(.blue))
            case .underline: return ([], .underline(true))
            case .strikethrough: return ([], .strikethrough(true))
            case .decorationColor: return ([.underline(true)], .decorationColor(.green))
            case .language, .fontFeatures: return nil
            case .link: return ([.link(url)], .link(otherURL))
            case .textAlignment: return ([], .textAlignment(.center))
            case .firstLineHeadIndent: return ([], .firstLineHeadIndent(4.0))
            case .headIndent: return ([], .headIndent(5.0))
            case .tailIndent: return ([], .tailIndent(-60.0))
            case .firstIndentLineCount:
                return ([.firstLineHeadIndent(20.0)], .firstIndentLineCount(2))
            case .paragraphSpacingBefore: return ([], .paragraphSpacingBefore(7.0))
            case .paragraphSpacing: return ([], .paragraphSpacing(8.0))
            case .lineHeightMultiple: return ([], .lineHeightMultiple(2.0))
            case .minimumLineHeight: return ([], .minimumLineHeight(90.0))
            case .maximumLineHeight: return ([], .maximumLineHeight(9.0))
            case .lineSpacing: return ([], .lineSpacing(10.0))
            }
        }

        let string = "abc abc abc abc abc abc\nabc abc"
        let resolver = FrameResolver()
        resolver.frameWidth = 100.0
        resolver.frameHeight = 2000.0

        for name in Attribute.Name.allCases {
            guard let (base, changed) = change(of: name) else {
                continue
            }

            var text = Typesetter(string: string, defaultAttributes: [.typeface(typeface)])
            if !base.isEmpty {
                text.setAttributes(base, in: 0 ..< text.length)
            }
            var other = text
            XCTAssertTrue(other.setAttribute(changed, in: 0 ..< other.length), "\(name)")

            resolver.typesetter = text
            let first = try XCTUnwrap(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
            resolver.typesetter = other
            let second = try XCTUnwrap(resolver.makeFrame(codeUnitRange: 0 ..< other.length))

            XCTAssertNotEqual(first, second, "\(name)")
        }
    }

    func testADefaultColorPaintsTheRuns() {
        let text = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .foregroundColor(.red)])
        let runs = text.makeSimpleLine(codeUnitRange: 0 ..< 3).runs

        XCTAssertEqual(runs.first?.foregroundColor, .red)
    }

    func testAReplacementIsNotUsedAsADefault() {
        final class Box: TextReplacement {
            var ascent: CGFloat { 10.0 }
            var descent: CGFloat { 2.0 }
            var leading: CGFloat { 0.0 }
            var width: CGFloat { 30.0 }
            func draw(in context: CGContext) { }
        }

        XCTAssertEqual(
            Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .replacement(Box())]),
            Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        )
    }

    func testAttributedStringFollowsTheEdits() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)

        XCTAssertEqual(text.attributedString.string, "abc")

        XCTAssertTrue(text.append("de"))
        XCTAssertEqual(text.attributedString.string, "abcde")
        XCTAssertEqual(text.attributedString.length, 5)
    }

    func testManyAttributesAreSetInOneShapingOfTheParagraph() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let text = NSMutableAttributedString(string: String(repeating: "abc ", count: 4000))

        // A change of an attribute shapes its paragraph again unless it is made in a batch. This
        // is one paragraph of 16,000 code units with 500 colors, which took half a minute.
        for index in 0 ..< 500 {
            text.addAttribute(
                .foregroundColor,
                value: UIColor(white: CGFloat(index % 10) / 10.0, alpha: 1.0),
                range: NSRange(location: index * 20, length: 5)
            )
        }

        let start = Date()
        let typesetter = Typesetter(text: text, defaultAttributes: defaults)

        XCTAssertLessThan(Date().timeIntervalSince(start), 5.0)
        XCTAssertEqual(typesetter.length, 16000)
        XCTAssertNotNil(typesetter.attribute(.foregroundColor, at: 20))
    }

    func testEditing() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(defaultAttributes: defaults)

        text.beginEditing()
        XCTAssertTrue(text.append("abc"))
        XCTAssertTrue(text.insert("x", at: 1))
        XCTAssertFalse(text.insert("x", at: 9))
        XCTAssertTrue(text.replace(0 ..< 1, with: "yy"))

        // A batch takes attributes too, and no line can be made in it.
        XCTAssertTrue(text.setAttribute(.backgroundColor(.blue), in: 1 ..< 3))
        text.endEditing()

        XCTAssertEqual(text.string, "yyxbc")
        XCTAssertEqual(text.attribute(.backgroundColor, at: 1), .backgroundColor(.blue))

        XCTAssertTrue(text.removeAttribute(.backgroundColor, in: 1 ..< 3))
        XCTAssertNil(text.attribute(.backgroundColor, at: 1))

        XCTAssertTrue(text.delete(in: 0 ..< 2))
        XCTAssertEqual(text.string, "xbc")

        // A copy does not follow the edits of the text.
        let typesetter = text
        text.setString("a")
        XCTAssertEqual(typesetter.string, "xbc")
        XCTAssertEqual(typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3).codeUnitRange, 0 ..< 3)

        var copy = typesetter
        copy.append("d")
        XCTAssertEqual(copy.string, "xbcd")
        XCTAssertEqual(typesetter.string, "xbc")
        XCTAssertEqual(copy.makeSimpleLine(codeUnitRange: 0 ..< 4).codeUnitRange, 0 ..< 4)
    }

    func testCopiesAreIndependent() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)
        let original = text

        // A copy shares the text until it is edited.
        XCTAssertTrue(text.storage === original.storage)

        // The first edit of a text that Core cannot edit, or that is shared, copies it.
        text.append("d")
        XCTAssertFalse(text.storage === original.storage)
        XCTAssertEqual(text.string, "abcd")
        XCTAssertEqual(original.string, "abc")
        XCTAssertEqual(original.attributedString.string, "abc")

        // The edits that follow change it in place, as nobody shares it.
        let edited = text
        text = Typesetter(defaultAttributes: defaults)
        text.append("xy")
        let storage = ObjectIdentifier(text.storage)
        text.append("z")
        XCTAssertEqual(ObjectIdentifier(text.storage), storage)
        XCTAssertEqual(edited.string, "abcd")

        // A text that is shared is copied, even if it can be edited in place otherwise.
        var shared = text
        shared.append("w")
        XCTAssertFalse(shared.storage === text.storage)
        XCTAssertEqual(text.string, "xyz")
        XCTAssertEqual(shared.string, "xyzw")
    }

    func testEquality() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 3, length: 3))

        // A copy is equal at once, and stays equal to what it was copied from until it is edited.
        var text = Typesetter(text: source, defaultAttributes: defaults)
        let copy = text
        XCTAssertEqual(text, copy)

        // Separate texts are equal if they hold the same string and the same attributes.
        var other = Typesetter(text: source, defaultAttributes: defaults)
        XCTAssertFalse(text.storage === other.storage)
        XCTAssertEqual(text, other)

        // A text that was edited is the same as one that was made from the result.
        text.append("d")
        XCTAssertNotEqual(text, copy)
        other = Typesetter(text: text.attributedString, defaultAttributes: defaults)
        XCTAssertEqual(text, other)

        text.setAttribute(.foregroundColor(.blue), in: 0 ..< 1)
        XCTAssertNotEqual(text, other)
        other.setAttribute(.foregroundColor(.blue), in: 0 ..< 1)
        XCTAssertEqual(text, other)

        // Another string, another length, or other default attributes make a difference.
        XCTAssertNotEqual(
            Typesetter(string: "abc", defaultAttributes: defaults),
            Typesetter(string: "abd", defaultAttributes: defaults)
        )
        XCTAssertNotEqual(
            Typesetter(string: "abc", defaultAttributes: defaults),
            Typesetter(string: "abcd", defaultAttributes: defaults)
        )
        XCTAssertNotEqual(
            Typesetter(string: "abc", defaultAttributes: defaults),
            Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .typeSize(12.0)])
        )
    }

    func testKeysThatStandForNoAttributeAreNotKept() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let key = NSAttributedString.Key("note")
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(key, value: "mine", range: NSRange(location: 3, length: 3))

        let noted = Typesetter(text: source, defaultAttributes: defaults)

        XCTAssertEqual(noted, Typesetter(string: "abcabc", defaultAttributes: defaults))
        XCTAssertNil(noted.attributedString.attribute(key, at: 3, effectiveRange: nil))
    }

    func testALinkIsSetReadAndRemoved() throws {
        // Longer than what fits in a tagged pointer.
        let url = try XCTUnwrap(URL(string: "https://example.com/a-long-path?query=1"))
        var text = Typesetter(string: "abc abc", defaultAttributes: [.typeface(typeface)])

        XCTAssertTrue(text.setAttribute(.link(url), in: 4 ..< 7))
        XCTAssertNil(text.attribute(.link, at: 3))
        XCTAssertEqual(text.attribute(.link, at: 4), .link(url))

        XCTAssertTrue(text.insert("cab ", at: 0))
        XCTAssertNil(text.attribute(.link, at: 7))
        XCTAssertEqual(text.attribute(.link, at: 8), .link(url))

        // Text that is typed right after a link is a part of it.
        XCTAssertTrue(text.append("c"))
        XCTAssertEqual(text.attribute(.link, at: text.length - 1), .link(url))

        XCTAssertTrue(text.removeAttribute(.link, in: 0 ..< text.length))
        XCTAssertNil(text.attribute(.link, at: 8))
    }

    func testLinksAreComparedByTheirURL() throws {
        let defaults: [Attribute] = [.typeface(typeface)]

        func linked(_ address: String) throws -> Typesetter {
            var text = Typesetter(string: "abc", defaultAttributes: defaults)
            text.setAttribute(.link(try XCTUnwrap(URL(string: address))), in: 0 ..< 3)
            return text
        }

        let first = try linked("https://example.com/a-long-path")

        XCTAssertEqual(first, try linked("https://example.com/a-long-path"))
        XCTAssertNotEqual(first, try linked("https://example.com/another-path"))
        XCTAssertNotEqual(first, Typesetter(string: "abc", defaultAttributes: defaults))
    }

    func testALinkIsConvertedFromAndToAnAttributedString() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/a-long-path"))
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(.link, value: url, range: NSRange(location: 0, length: 3))
        source.addAttribute(.link, value: url.absoluteString, range: NSRange(location: 3, length: 3))

        let text = Typesetter(text: source, defaultAttributes: [.typeface(typeface)])

        XCTAssertEqual(text.attribute(.link, at: 0), .link(url))
        XCTAssertEqual(text.attribute(.link, at: 3), .link(url))

        var range = NSRange()
        let value = text.attributedString.attribute(
            .link,
            at: 0,
            longestEffectiveRange: &range,
            in: NSRange(location: 0, length: 6)
        )

        XCTAssertEqual(value as? URL, url)
        XCTAssertEqual(range, NSRange(location: 0, length: 6))
    }

    func testALinkIsReadOnceItsTypesetterIsGone() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/a-long-path"))
        var original: Typesetter? = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        original?.setAttribute(.link(try XCTUnwrap(URL(string: url.absoluteString))), in: 0 ..< 3)

        let copy = try XCTUnwrap(original)
        original = nil

        XCTAssertEqual(copy.attribute(.link, at: 0), .link(url))
    }

    func testEqualityWithReplacements() {
        final class Box: TextReplacement {
            var ascent: CGFloat { 10.0 }
            var descent: CGFloat { 2.0 }
            var leading: CGFloat { 0.0 }
            var width: CGFloat { 30.0 }
            func draw(in context: CGContext) { }
        }

        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        weak var weakBox: Box?

        autoreleasepool {
            let box = Box()
            weakBox = box

            let source = NSMutableAttributedString(string: "a\u{FFFC}b")
            source.addAttribute(.replacement, value: box, range: NSRange(location: 1, length: 1))

            // Separate texts that hold the same replacement are equal, however they were built.
            let first = Typesetter(text: source, defaultAttributes: defaults)
            var built = Typesetter(defaultAttributes: defaults)
            built.append("a\u{FFFC}b")
            built.setAttribute(.replacement(box), in: 1 ..< 2)

            XCTAssertEqual(first, Typesetter(text: source, defaultAttributes: defaults))
            XCTAssertEqual(first, built)

            // Another replacement makes a difference.
            var other = built
            other.setAttribute(.replacement(Box()), in: 1 ..< 2)
            XCTAssertNotEqual(built, other)
        }

        // Nothing keeps the replacement once the texts are gone.
        XCTAssertNil(weakBox)
    }

    func testDefaultColorsAreCompared() {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var colored = defaults
        colored.append(.foregroundColor(.red))

        XCTAssertNotEqual(
            Typesetter(string: "abc", defaultAttributes: defaults),
            Typesetter(string: "abc", defaultAttributes: colored)
        )
    }

    func testAttributesAreSetInOneBatch() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(defaultAttributes: defaults)
        text.append(String(repeating: "abc ", count: 100))

        // Core removes a paragraph attribute from whole paragraphs only, so the range is all of it.
        let range = 0 ..< text.length

        // The attributes are set in a batch of their own, which is over when the call returns.
        text.setAttributes([.foregroundColor(.red), .underline(true), .headIndent(20.0)], in: range)
        XCTAssertFalse(text.storage.isEditing)
        XCTAssertEqual(text.attribute(.foregroundColor, at: 0), .foregroundColor(.red))
        XCTAssertEqual(text.attribute(.headIndent, at: 0), .headIndent(20.0))

        text.removeAttribute(.headIndent, in: range)
        XCTAssertNil(text.attribute(.headIndent, at: 0))

        // A batch of the caller is joined, not nested, and it stays open until the caller ends it.
        text.beginEditing()
        text.setAttributes([.foregroundColor(.blue), .lineSpacing(4.0)], in: range)
        XCTAssertTrue(text.storage.isEditing)
        text.endEditing()
        XCTAssertFalse(text.storage.isEditing)
        XCTAssertEqual(text.attribute(.foregroundColor, at: 0), .foregroundColor(.blue))
        XCTAssertEqual(text.makeSimpleLine(codeUnitRange: 0 ..< 10).codeUnitRange, 0 ..< 10)
    }

    func testResolverKeepsTheTextThatItWasGiven() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(20.0)]
        var text = Typesetter(defaultAttributes: defaults)
        text.append("abc")

        let resolver = FrameResolver()
        resolver.typesetter = text
        resolver.frameWidth = 10000.0
        resolver.frameHeight = 10000.0

        // The resolver shares the text, so the edit goes to a copy of it.
        text.append("abc")
        XCTAssertEqual(text.string, "abcabc")
        XCTAssertEqual(resolver.typesetter.string, "abc")

        let frame = try XCTUnwrap(resolver.makeFrame(codeUnitRange: 0 ..< 3))
        XCTAssertEqual(frame.codeUnitRange, 0 ..< 3)
    }

    func testAParagraphStyleIsConverted() throws {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.headIndent = 20
        let source = NSAttributedString(string: "abc", attributes: [.paragraphStyle: style])

        let text = Typesetter(text: source, defaultAttributes: [])

        XCTAssertEqual(text.attribute(.textAlignment, at: 0), .textAlignment(.center))
        XCTAssertEqual(text.attribute(.headIndent, at: 0), .headIndent(20.0))
        XCTAssertNil(text.attribute(.lineSpacing, at: 0))

        let result = try XCTUnwrap(
            text.attributedString.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        )
        XCTAssertEqual(result.alignment, .center)
        XCTAssertEqual(result.headIndent, 20)
    }

    func testBoundaries() {
        // No typeface is needed to find where the words and the paragraphs are.
        let text = Typesetter(string: "Hello, world\nbye", defaultAttributes: [])

        XCTAssertEqual(text.findBoundary(from: 0, type: .word, direction: .forward), 5)
        XCTAssertEqual(text.findBoundary(from: 12, type: .word, direction: .backward), 7)
        XCTAssertEqual(text.findBoundary(from: 14, type: .paragraph, direction: .backward), 13)
        XCTAssertNil(text.findBoundary(from: 16, type: .grapheme, direction: .forward))
        XCTAssertEqual(text.boundaryRange(at: 1, type: .word), 0 ..< 5)
        XCTAssertEqual(text.boundaryRange(at: 12, type: .paragraph), 0 ..< 13)
        XCTAssertEqual(text.boundaryRange(at: 16, type: .word), 16 ..< 16)
        XCTAssertNil(text.boundaryRange(at: 17, type: .word))
    }

    func testMissingTypeface() {
        // A text without a typeface can be made, but its lines cannot.
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")

        XCTAssertEqual(text.string, "abc")
        XCTAssertEqual(text.findBoundary(from: 0, type: .grapheme, direction: .forward), 1)
    }
}
