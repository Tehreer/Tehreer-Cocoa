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

import Testing
import UIKit
@testable import TehreerCocoa

private let typeface = FontFile(path: TestFonts.path("Roboto-Regular.abc.ttf"))!.typefaces[0]

private final class Box: TextReplacement {
    var ascent: CGFloat { 10.0 }
    var descent: CGFloat { 2.0 }
    var leading: CGFloat { 0.0 }
    var width: CGFloat { 30.0 }
    func draw(in context: CGContext) { }
}

private let valuesToReadBack: [Attribute] = [
    .typeface(typeface), .typeSize(12.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0),
    .obliqueness(0.25), .replacement(Box()), .foregroundColor(.red), .backgroundColor(.blue),
    .underline(true), .strikethrough(true), .decorationColor(.green),
    .language(SFNTTag("URD ")), .fontFeatures([SFNTTag("liga"): 0]),
    .link(URL(string: "https://example.com")!), .textAlignment(.trailing),
    .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0), .firstIndentLineCount(2),
    .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0), .lineHeightMultiple(1.25),
    .minimumLineHeight(9.0), .maximumLineHeight(90.0), .lineSpacing(10.0)
]

private let valuesToUseAsDefaults: [Attribute] = [
    .typeSize(24.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0), .obliqueness(0.25),
    .foregroundColor(.red), .backgroundColor(.blue), .underline(true), .strikethrough(true),
    .decorationColor(.green), .language(SFNTTag("URD ")), .fontFeatures([SFNTTag("liga"): 0]),
    .link(URL(string: "https://example.com/a-long-path")!), .textAlignment(.center),
    .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0), .firstIndentLineCount(2),
    .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0), .lineHeightMultiple(1.25),
    .minimumLineHeight(90.0), .maximumLineHeight(9.0), .lineSpacing(10.0)
]

/// Tests of the text of Core, which is made from attributed strings and can be edited.
struct TypesetterTextTests {
    @Test func `plain text`() {
        let text = Typesetter(string: "abc", defaultAttributes: [])

        #expect(text.length == 3)
        #expect(text.string == "abc")
        #expect(text.string(in: 1 ..< 3) == "bc")
        #expect(text.string(in: 2 ..< 5) == nil)
    }

    @Test func attributes() throws {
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

        let first = try #require(text.attributes(at: 0))
        #expect(first.length == 3)
        #expect(text.attribute(.typeface, at: 0) == .typeface(typeface))
        #expect(text.attribute(.typeSize, at: 0) == .typeSize(20.0))
        #expect(text.attribute(.foregroundColor, at: 0) == nil)

        let second = try #require(text.attributes(at: 3))
        #expect(second.length == 3)
        #expect(text.attribute(.foregroundColor, at: 3) == .foregroundColor(.red))
        #expect(text.attribute(.underline, at: 3) == .underline(true))
        #expect(text.attribute(.fontFeatures, at: 3) == .fontFeatures([SFNTTag("liga"): 0]))

        #expect(text.attributes(at: 6) == nil)
        #expect(text.attribute(.typeSize, at: 6) == nil)

        // It is converted back with the keys that it came with.
        let result = text.attributedString
        #expect(result.string == "abcabc")
        #expect((result.attribute(.typeSize, at: 0, effectiveRange: nil) as? CGFloat) == 20.0)
        #expect(
            (result.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? UIColor) == .red
        )
        #expect((result.attribute(.underlineStyle, at: 3, effectiveRange: nil) as? Int) == 1)
    }

    @Test func `the values to read back are of every attribute`() {
        #expect(valuesToReadBack.map { $0.name } == Attribute.Name.allCases)
    }

    @Test(arguments: valuesToReadBack)
    func `every attribute is read back as it was set`(attribute: Attribute) {
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")

        #expect(text.attribute(attribute.name, at: 1) == nil)
        #expect(text.setAttribute(attribute, in: 0 ..< 3) == true)
        #expect(text.attribute(attribute.name, at: 1) == attribute)
        #expect(text.removeAttribute(attribute.name, in: 0 ..< 3) == true)
        #expect(text.attribute(attribute.name, at: 1) == nil)

        #expect(text.setAttribute(attribute, in: 0 ..< 9) == false)
    }

    @Test func `a false decoration switches off a default one`() {
        var text = Typesetter(
            string: "abc abc",
            defaultAttributes: [.typeface(typeface), .underline(true), .strikethrough(true)]
        )

        func runs() -> [GlyphRun] {
            return text.makeSimpleLine(codeUnitRange: 0 ..< text.length).runs.map { $0 }
        }

        #expect(text.setAttribute(.underline(false), in: 4 ..< 7) == true)
        #expect(text.attribute(.underline, at: 4) == .underline(false))
        #expect(runs().map { $0.hasUnderline } == [true, false])
        #expect(runs().map { $0.hasStrikethrough } == [true, true])

        // Without the attribute, the default one applies again.
        #expect(text.removeAttribute(.underline, in: 4 ..< 7) == true)
        #expect(text.attribute(.underline, at: 4) == nil)
        #expect(!runs().contains { !$0.hasUnderline })
    }

    @Test func `the values to use as defaults are of every attribute that can be one`() {
        // The typeface is a default in every text here, and a replacement is not used as one.
        #expect(
            valuesToUseAsDefaults.map { $0.name }
                == Attribute.Name.allCases.filter { $0 != .typeface && $0 != .replacement }
        )
    }

    @Test(arguments: valuesToUseAsDefaults)
    func `a default attribute acts as one that is set on the whole text`(
        attribute: Attribute
    ) throws {
        func frame(_ typesetter: Typesetter) -> ComposedFrame? {
            let resolver = FrameResolver()
            resolver.typesetter = typesetter
            resolver.frameWidth = 100.0
            resolver.frameHeight = 2000.0

            return resolver.makeFrame(codeUnitRange: 0 ..< typesetter.length)
        }

        let string = "abc abc abc abc abc abc\nabc abc"
        let plain = Typesetter(string: string, defaultAttributes: [.typeface(typeface)])
        let defaulted = Typesetter(
            string: string,
            defaultAttributes: [.typeface(typeface), attribute]
        )
        var whole = plain
        #expect(whole.setAttribute(attribute, in: 0 ..< whole.length) == true)

        #expect(defaulted != plain)
        #expect(defaulted.attribute(attribute.name, at: 0) == nil)

        let defaultedFrame = try #require(frame(defaulted))
        #expect(defaultedFrame == frame(whole))
    }

    @Test func `runs tell their obliqueness`() {
        let defaults: [Attribute] = [.typeface(typeface)]
        let upright = Typesetter(string: "abc", defaultAttributes: defaults)
        var slanted = upright
        slanted.setAttribute(.obliqueness(0.25), in: 0 ..< 3)

        let line = slanted.makeSimpleLine(codeUnitRange: 0 ..< 3)

        #expect(line.runs.first?.obliqueness == 0.25)
        #expect(line != upright.makeSimpleLine(codeUnitRange: 0 ..< 3))
    }

    @Test func `runs are split by a link and tell it`() throws {
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        let other = try #require(URL(string: "https://example.com/another-path"))
        let plain = Typesetter(string: "abcabc", defaultAttributes: [.typeface(typeface)])

        func line(linking address: URL) -> ComposedLine {
            var text = plain
            text.setAttribute(.link(address), in: 3 ..< 6)
            return text.makeSimpleLine(codeUnitRange: 0 ..< 6)
        }

        let runs = line(linking: url).runs

        #expect(runs.map { $0.codeUnitRange } == [0 ..< 3, 3 ..< 6])
        #expect(runs.map { $0.link } == [nil, url])
        #expect(line(linking: url) == line(linking: url))
        #expect(line(linking: url) != line(linking: other))

        let defaulted = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .link(url)])

        #expect(defaulted.makeSimpleLine(codeUnitRange: 0 ..< 3).runs.first?.link == url)
    }

    /// The language and the font features show as other glyphs, which the test fonts lack.
    @Test(arguments: Attribute.Name.allCases.filter { $0 != .language && $0 != .fontFeatures })
    func `every attribute that shows tells frames apart`(name: Attribute.Name) throws {
        let variable = try #require(FontFile(path: TestFonts.path("Roboto-Variable.abc.ttf")))
        let another = variable.typefaces[0]
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        let otherURL = try #require(URL(string: "https://example.com/another-path"))

        // A value that shows, with what it needs to show. A new attribute does not build until it
        // is here.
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

        let (base, changed) = try #require(change(of: name))
        var text = Typesetter(string: string, defaultAttributes: [.typeface(typeface)])
        if !base.isEmpty {
            text.setAttributes(base, in: 0 ..< text.length)
        }
        var other = text
        #expect(other.setAttribute(changed, in: 0 ..< other.length) == true)

        resolver.typesetter = text
        let first = try #require(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
        resolver.typesetter = other
        let second = try #require(resolver.makeFrame(codeUnitRange: 0 ..< other.length))

        #expect(first != second)
    }

    @Test func `a default color paints the runs`() {
        let text = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .foregroundColor(.red)])
        let runs = text.makeSimpleLine(codeUnitRange: 0 ..< 3).runs

        #expect(runs.first?.foregroundColor == .red)
    }

    @Test func `a replacement is not used as a default`() {
        #expect(
            Typesetter(string: "abc", defaultAttributes: [.typeface(typeface), .replacement(Box())])
                == Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        )
    }

    @Test func `attributed string follows the edits`() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)

        #expect(text.attributedString.string == "abc")

        #expect(text.append("de") == true)
        #expect(text.attributedString.string == "abcde")
        #expect(text.attributedString.length == 5)
    }

    @Test func `many attributes are set in one shaping of the paragraph`() throws {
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

        #expect(Date().timeIntervalSince(start) < 5.0)
        #expect(typesetter.length == 16000)
        #expect(typesetter.attribute(.foregroundColor, at: 20) != nil)
    }

    @Test func editing() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(defaultAttributes: defaults)

        text.beginEditing()
        #expect(text.append("abc") == true)
        #expect(text.insert("x", at: 1) == true)
        #expect(text.insert("x", at: 9) == false)
        #expect(text.replace(0 ..< 1, with: "yy") == true)

        // A batch takes attributes too, and no line can be made in it.
        #expect(text.setAttribute(.backgroundColor(.blue), in: 1 ..< 3) == true)
        text.endEditing()

        #expect(text.string == "yyxbc")
        #expect(text.attribute(.backgroundColor, at: 1) == .backgroundColor(.blue))

        #expect(text.removeAttribute(.backgroundColor, in: 1 ..< 3) == true)
        #expect(text.attribute(.backgroundColor, at: 1) == nil)

        #expect(text.delete(in: 0 ..< 2) == true)
        #expect(text.string == "xbc")

        // A copy does not follow the edits of the text.
        let typesetter = text
        text.setString("a")
        #expect(typesetter.string == "xbc")
        #expect(typesetter.makeSimpleLine(codeUnitRange: 0 ..< 3).codeUnitRange == 0 ..< 3)

        var copy = typesetter
        copy.append("d")
        #expect(copy.string == "xbcd")
        #expect(typesetter.string == "xbc")
        #expect(copy.makeSimpleLine(codeUnitRange: 0 ..< 4).codeUnitRange == 0 ..< 4)
    }

    @Test func `copies are independent`() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)
        let original = text

        // A copy shares the text until it is edited.
        #expect(text.storage === original.storage)

        // The first edit of a text that Core cannot edit, or that is shared, copies it.
        text.append("d")
        #expect(!(text.storage === original.storage))
        #expect(text.string == "abcd")
        #expect(original.string == "abc")
        #expect(original.attributedString.string == "abc")

        // The edits that follow change it in place, as nobody shares it.
        let edited = text
        text = Typesetter(defaultAttributes: defaults)
        text.append("xy")
        let storage = ObjectIdentifier(text.storage)
        text.append("z")
        #expect(ObjectIdentifier(text.storage) == storage)
        #expect(edited.string == "abcd")

        // A text that is shared is copied, even if it can be edited in place otherwise.
        var shared = text
        shared.append("w")
        #expect(!(shared.storage === text.storage))
        #expect(text.string == "xyz")
        #expect(shared.string == "xyzw")
    }

    @Test func equality() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 3, length: 3))

        // A copy is equal at once, and stays equal to what it was copied from until it is edited.
        var text = Typesetter(text: source, defaultAttributes: defaults)
        let copy = text
        #expect(text == copy)

        // Separate texts are equal if they hold the same string and the same attributes.
        var other = Typesetter(text: source, defaultAttributes: defaults)
        #expect(!(text.storage === other.storage))
        #expect(text == other)

        // A text that was edited is the same as one that was made from the result.
        text.append("d")
        #expect(text != copy)
        other = Typesetter(text: text.attributedString, defaultAttributes: defaults)
        #expect(text == other)

        text.setAttribute(.foregroundColor(.blue), in: 0 ..< 1)
        #expect(text != other)
        other.setAttribute(.foregroundColor(.blue), in: 0 ..< 1)
        #expect(text == other)

        // Another string, another length, or other default attributes make a difference.
        #expect(
            Typesetter(string: "abc", defaultAttributes: defaults)
                != Typesetter(string: "abd", defaultAttributes: defaults)
        )
        #expect(
            Typesetter(string: "abc", defaultAttributes: defaults)
                != Typesetter(string: "abcd", defaultAttributes: defaults)
        )
        #expect(
            Typesetter(string: "abc", defaultAttributes: defaults)
                != Typesetter(
                    string: "abc",
                    defaultAttributes: [.typeface(typeface), .typeSize(12.0)]
                )
        )
    }

    @Test func `keys that stand for no attribute are not kept`() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let key = NSAttributedString.Key("note")
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(key, value: "mine", range: NSRange(location: 3, length: 3))

        let noted = Typesetter(text: source, defaultAttributes: defaults)

        #expect(noted == Typesetter(string: "abcabc", defaultAttributes: defaults))
        #expect(noted.attributedString.attribute(key, at: 3, effectiveRange: nil) == nil)
    }

    @Test func `a link is set read and removed`() throws {
        // Longer than what fits in a tagged pointer.
        let url = try #require(URL(string: "https://example.com/a-long-path?query=1"))
        var text = Typesetter(string: "abc abc", defaultAttributes: [.typeface(typeface)])

        #expect(text.setAttribute(.link(url), in: 4 ..< 7) == true)
        #expect(text.attribute(.link, at: 3) == nil)
        #expect(text.attribute(.link, at: 4) == .link(url))

        #expect(text.insert("cab ", at: 0) == true)
        #expect(text.attribute(.link, at: 7) == nil)
        #expect(text.attribute(.link, at: 8) == .link(url))

        // Text that is typed right after a link is a part of it.
        #expect(text.append("c") == true)
        #expect(text.attribute(.link, at: text.length - 1) == .link(url))

        #expect(text.removeAttribute(.link, in: 0 ..< text.length) == true)
        #expect(text.attribute(.link, at: 8) == nil)
    }

    @Test func `links are compared by their URL`() throws {
        let defaults: [Attribute] = [.typeface(typeface)]

        func linked(_ address: String) throws -> Typesetter {
            var text = Typesetter(string: "abc", defaultAttributes: defaults)
            text.setAttribute(.link(try #require(URL(string: address))), in: 0 ..< 3)
            return text
        }

        let first = try linked("https://example.com/a-long-path")

        try #expect(first == linked("https://example.com/a-long-path"))
        try #expect(first != linked("https://example.com/another-path"))
        #expect(first != Typesetter(string: "abc", defaultAttributes: defaults))
    }

    @Test func `a link is converted from and to an attributed string`() throws {
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(.link, value: url, range: NSRange(location: 0, length: 3))
        source.addAttribute(.link, value: url.absoluteString, range: NSRange(location: 3, length: 3))

        let text = Typesetter(text: source, defaultAttributes: [.typeface(typeface)])

        #expect(text.attribute(.link, at: 0) == .link(url))
        #expect(text.attribute(.link, at: 3) == .link(url))

        var range = NSRange()
        let value = text.attributedString.attribute(
            .link,
            at: 0,
            longestEffectiveRange: &range,
            in: NSRange(location: 0, length: 6)
        )

        #expect((value as? URL) == url)
        #expect(range == NSRange(location: 0, length: 6))
    }

    @Test func `a link is read once its typesetter is gone`() throws {
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        var original: Typesetter? = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        original?.setAttribute(.link(try #require(URL(string: url.absoluteString))), in: 0 ..< 3)

        let copy = try #require(original)
        original = nil

        #expect(copy.attribute(.link, at: 0) == .link(url))
    }

    @Test func `equality with replacements`() async throws {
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

            #expect(first == Typesetter(text: source, defaultAttributes: defaults))
            #expect(first == built)

            // Another replacement makes a difference.
            var other = built
            other.setAttribute(.replacement(Box()), in: 1 ..< 2)
            #expect(built != other)
        }

        // Nothing keeps the replacement once the texts are gone. The replacement manager can hold it
        // for a moment, when a test that runs at the same time makes it sweep.
        for _ in 0 ..< 500 where weakBox != nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        #expect(weakBox == nil)
    }

    @Test func `default colors are compared`() {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var colored = defaults
        colored.append(.foregroundColor(.red))

        #expect(
            Typesetter(string: "abc", defaultAttributes: defaults)
                != Typesetter(string: "abc", defaultAttributes: colored)
        )
    }

    @Test func `attributes are set in one batch`() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(defaultAttributes: defaults)
        text.append(String(repeating: "abc ", count: 100))

        // Core removes a paragraph attribute from whole paragraphs only, so the range is all of it.
        let range = 0 ..< text.length

        // The attributes are set in a batch of their own, which is over when the call returns.
        text.setAttributes([.foregroundColor(.red), .underline(true), .headIndent(20.0)], in: range)
        #expect(!text.storage.isEditing)
        #expect(text.attribute(.foregroundColor, at: 0) == .foregroundColor(.red))
        #expect(text.attribute(.headIndent, at: 0) == .headIndent(20.0))

        text.removeAttribute(.headIndent, in: range)
        #expect(text.attribute(.headIndent, at: 0) == nil)

        // A batch of the caller is joined, not nested, and it stays open until the caller ends it.
        text.beginEditing()
        text.setAttributes([.foregroundColor(.blue), .lineSpacing(4.0)], in: range)
        #expect(text.storage.isEditing)
        text.endEditing()
        #expect(!text.storage.isEditing)
        #expect(text.attribute(.foregroundColor, at: 0) == .foregroundColor(.blue))
        #expect(text.makeSimpleLine(codeUnitRange: 0 ..< 10).codeUnitRange == 0 ..< 10)
    }

    @Test func `resolver keeps the text that it was given`() throws {
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(20.0)]
        var text = Typesetter(defaultAttributes: defaults)
        text.append("abc")

        let resolver = FrameResolver()
        resolver.typesetter = text
        resolver.frameWidth = 10000.0
        resolver.frameHeight = 10000.0

        // The resolver shares the text, so the edit goes to a copy of it.
        text.append("abc")
        #expect(text.string == "abcabc")
        #expect(resolver.typesetter.string == "abc")

        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))
        #expect(frame.codeUnitRange == 0 ..< 3)
    }

    @Test func `a paragraph style is converted`() throws {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.headIndent = 20
        let source = NSAttributedString(string: "abc", attributes: [.paragraphStyle: style])

        let text = Typesetter(text: source, defaultAttributes: [])

        #expect(text.attribute(.textAlignment, at: 0) == .textAlignment(.center))
        #expect(text.attribute(.headIndent, at: 0) == .headIndent(20.0))
        #expect(text.attribute(.lineSpacing, at: 0) == nil)

        let result = try #require(
            text.attributedString.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        )
        #expect(result.alignment == .center)
        #expect(result.headIndent == 20)
    }

    @Test func boundaries() {
        // No typeface is needed to find where the words and the paragraphs are.
        let text = Typesetter(string: "Hello, world\nbye", defaultAttributes: [])

        #expect(text.findBoundary(from: 0, type: .word, direction: .forward) == 5)
        #expect(text.findBoundary(from: 12, type: .word, direction: .backward) == 7)
        #expect(text.findBoundary(from: 14, type: .paragraph, direction: .backward) == 13)
        #expect(text.findBoundary(from: 16, type: .grapheme, direction: .forward) == nil)
        #expect(text.boundaryRange(at: 1, type: .word) == 0 ..< 5)
        #expect(text.boundaryRange(at: 12, type: .paragraph) == 0 ..< 13)
        #expect(text.boundaryRange(at: 16, type: .word) == 16 ..< 16)
        #expect(text.boundaryRange(at: 17, type: .word) == nil)
    }

    @Test func `missing typeface`() {
        // A text without a typeface can be made, but its lines cannot.
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")

        #expect(text.string == "abc")
        #expect(text.findBoundary(from: 0, type: .grapheme, direction: .forward) == 1)
    }

    @Test func `the default attributes can be left out`() {
        let text = NSAttributedString(
            string: "abc",
            attributes: [.typeface: typeface, .typeSize: CGFloat(20.0)]
        )

        #expect(Typesetter().defaultAttributes.isEmpty)
        #expect(Typesetter(string: "abc").string == "abc")
        #expect(Typesetter(text: text).makeSimpleLine(codeUnitRange: 0 ..< 3).width > 0.0)
    }
}
