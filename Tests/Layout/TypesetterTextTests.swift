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
private let features: Set = [FontFeature(tag: "liga", value: 0), FontFeature(tag: "salt", value: 2)]

private final class Box: TextReplacement {
    var ascent: CGFloat { 10.0 }
    var descent: CGFloat { 2.0 }
    var width: CGFloat { 30.0 }
    func draw(in context: CGContext) { }
}

private let valuesToReadBack: [Attribute] = [
    .typeface(typeface), .typeSize(12.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0),
    .obliqueness(0.25), .replacement(Box()), .foregroundColor(.red), .backgroundColor(.blue),
    .underline(true), .strikethrough(true), .decorationColor(.green),
    .language(SFNTTag("URD ")), .fontFeatures(features),
    .link(URL(string: "https://example.com")!), .textAlignment(.trailing),
    .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0), .firstIndentLineCount(2),
    .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0), .lineHeightMultiple(1.25),
    .minimumLineHeight(9.0), .maximumLineHeight(90.0), .lineSpacing(10.0)
]

private let valuesToUseAsDefaults: [Attribute] = [
    .typeSize(24.0), .scaleX(1.5), .scaleY(2.0), .baselineOffset(3.0), .obliqueness(0.25),
    .foregroundColor(.red), .backgroundColor(.blue), .underline(true), .strikethrough(true),
    .decorationColor(.green), .language(SFNTTag("URD ")), .fontFeatures(features),
    .link(URL(string: "https://example.com/a-long-path")!), .textAlignment(.center),
    .firstLineHeadIndent(4.0), .headIndent(5.0), .tailIndent(-6.0), .firstIndentLineCount(2),
    .paragraphSpacingBefore(7.0), .paragraphSpacing(8.0), .lineHeightMultiple(1.25),
    .minimumLineHeight(90.0), .maximumLineHeight(9.0), .lineSpacing(10.0)
]

/// Tests of the text of Core, which is made from attributed strings and can be edited.
struct TypesetterTextTests {
    @Test func `plain text`() {
        // Given
        let string = "abc"

        // When
        let text = Typesetter(string: string, defaultAttributes: [])

        // Then
        #expect(text.length == 3)
        #expect(text.string == "abc")
        #expect(text.string(inCodeUnitRange: 1 ..< 3) == "bc")
        #expect(text.string(inCodeUnitRange: 2 ..< 5) == nil)
    }

    private func makeAttributedSource() -> NSAttributedString {
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttributes(
            [.typeface: typeface, .typeSize: CGFloat(20.0)],
            range: NSRange(location: 0, length: 6)
        )
        source.addAttributes(
            [.foregroundColor: UIColor.red, .underlineStyle: 1, .fontFeatures: features],
            range: NSRange(location: 3, length: 3)
        )

        return source
    }

    @Test func `attributes are converted from an attributed string`() throws {
        // Given
        let source = makeAttributedSource()

        // When
        let text = Typesetter(text: source, defaultAttributes: [])

        // Then
        let first = try #require(text.attributes(forCodeUnitAt: 0))
        #expect(first.length == 3)
        #expect(text.attribute(.typeface, forCodeUnitAt: 0) == .typeface(typeface))
        #expect(text.attribute(.typeSize, forCodeUnitAt: 0) == .typeSize(20.0))
        #expect(text.attribute(.foregroundColor, forCodeUnitAt: 0) == nil)

        let second = try #require(text.attributes(forCodeUnitAt: 3))
        #expect(second.length == 3)
        #expect(text.attribute(.foregroundColor, forCodeUnitAt: 3) == .foregroundColor(.red))
        #expect(text.attribute(.underline, forCodeUnitAt: 3) == .underline(true))
        #expect(text.attribute(.fontFeatures, forCodeUnitAt: 3) == .fontFeatures(features))

        #expect(text.attributes(forCodeUnitAt: 6) == nil)
        #expect(text.attribute(.typeSize, forCodeUnitAt: 6) == nil)
    }

    @Test func `attributes are converted back with the keys that they came with`() {
        // Given
        let text = Typesetter(text: makeAttributedSource(), defaultAttributes: [])

        // When
        let result = text.attributedString

        // Then
        #expect(result.string == "abcabc")
        #expect((result.attribute(.typeSize, at: 0, effectiveRange: nil) as? CGFloat) == 20.0)
        #expect(
            (result.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? UIColor) == .red
        )
        #expect((result.attribute(.underlineStyle, at: 3, effectiveRange: nil) as? Int) == 1)
        #expect(
            (result.attribute(.fontFeatures, at: 3, effectiveRange: nil) as? Set<FontFeature>)
                == features
        )
    }

    @Test func `equal font features do not split the text`() throws {
        // Given
        let tags: [SFNTTag] = ["calt", "clig", "kern", "liga", "salt", "smcp", "ss01", "tnum"]
        let first = Set(tags.map { FontFeature(tag: $0, value: 1) })
        // A set of another capacity gives its elements in another order.
        var second = Set<FontFeature>(minimumCapacity: 1000)
        second.formUnion(first)
        try #require(first == second)
        try #require(Array(first) != Array(second))

        var text = Typesetter(defaultAttributes: [])
        text.append("abcabc")
        text.setAttribute(.fontFeatures(first), inCodeUnitRange: 0 ..< 3)

        // When
        text.setAttribute(.fontFeatures(second), inCodeUnitRange: 3 ..< 6)

        // Then
        #expect(text.attributes(forCodeUnitAt: 0)?.length == 6)
    }

    @Test func `the values to read back are of every attribute`() {
        // Given
        let allNames = Attribute.Name.allCases

        // When
        let names = valuesToReadBack.map { $0.name }

        // Then
        #expect(names == allNames)
    }

    @Test(arguments: valuesToReadBack)
    func `every attribute is read back as it was set`(attribute: Attribute) throws {
        // Given
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")
        try #require(text.attribute(attribute.name, forCodeUnitAt: 1) == nil)

        // When
        let isSet = text.setAttribute(attribute, inCodeUnitRange: 0 ..< 3)

        // Then
        #expect(isSet)
        #expect(text.attribute(attribute.name, forCodeUnitAt: 1) == attribute)
    }

    @Test(arguments: valuesToReadBack)
    func `every attribute is nil after it is removed`(attribute: Attribute) {
        // Given
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")
        text.setAttribute(attribute, inCodeUnitRange: 0 ..< 3)

        // When
        let isRemoved = text.removeAttribute(attribute.name, inCodeUnitRange: 0 ..< 3)

        // Then
        #expect(isRemoved)
        #expect(text.attribute(attribute.name, forCodeUnitAt: 1) == nil)
    }

    @Test(arguments: valuesToReadBack)
    func `no attribute is set after the end of the text`(attribute: Attribute) {
        // Given
        var text = Typesetter(defaultAttributes: [])
        text.append("abc")

        // When
        let isSet = text.setAttribute(attribute, inCodeUnitRange: 0 ..< 9)

        // Then
        #expect(!isSet)
    }

    private func makeDecoratedText() -> Typesetter {
        return Typesetter(
            string: "abc abc",
            defaultAttributes: [.typeface(typeface), .underline(true), .strikethrough(true)]
        )
    }

    @Test func `a false decoration switches off a default one`() {
        // Given
        var text = makeDecoratedText()

        // When
        let isSet = text.setAttribute(.underline(false), inCodeUnitRange: 4 ..< 7)

        // Then
        let runs = text.makeSimpleLine(codeUnitRange: 0 ..< 7).runs
        #expect(isSet)
        #expect(text.attribute(.underline, forCodeUnitAt: 4) == .underline(false))
        #expect(runs.map { $0.hasUnderline } == [true, false])
        #expect(runs.map { $0.hasStrikethrough } == [true, true])
    }

    @Test func `a default decoration applies again after a false one is removed`() {
        // Given
        var text = makeDecoratedText()
        text.setAttribute(.underline(false), inCodeUnitRange: 4 ..< 7)

        // When
        let isRemoved = text.removeAttribute(.underline, inCodeUnitRange: 4 ..< 7)

        // Then
        let runs = text.makeSimpleLine(codeUnitRange: 0 ..< 7).runs
        #expect(isRemoved)
        #expect(text.attribute(.underline, forCodeUnitAt: 4) == nil)
        #expect(!runs.contains { !$0.hasUnderline })
    }

    @Test func `the values to use as defaults are of every attribute that can be one`() {
        // Given
        // The typeface is a default in every text here, and a replacement is not used as one.
        let usableNames = Attribute.Name.allCases.filter { $0 != .typeface && $0 != .replacement }

        // When
        let names = valuesToUseAsDefaults.map { $0.name }

        // Then
        #expect(names == usableNames)
    }

    @Test(arguments: valuesToUseAsDefaults)
    func `a default attribute acts as one that is set on the whole text`(
        attribute: Attribute
    ) throws {
        // Given
        func frame(_ typesetter: Typesetter) -> ComposedFrame? {
            let resolver = FrameResolver()
            resolver.typesetter = typesetter
            resolver.frameWidth = 100.0
            resolver.frameHeight = 2000.0

            return resolver.makeFrame(codeUnitRange: 0 ..< typesetter.length)
        }

        let string = "abc abc abc abc abc abc\nabc abc"
        let plain = Typesetter(string: string, defaultAttributes: [.typeface(typeface)])
        var whole = plain
        let isSet = whole.setAttribute(attribute, inCodeUnitRange: 0 ..< whole.length)
        try #require(isSet)

        // When
        let defaulted = Typesetter(
            string: string,
            defaultAttributes: [.typeface(typeface), attribute]
        )
        let defaultedFrame = try #require(frame(defaulted))

        // Then
        #expect(defaulted != plain)
        #expect(defaulted.attribute(attribute.name, forCodeUnitAt: 0) == nil)
        #expect(defaultedFrame == frame(whole))
    }

    @Test func `runs tell their obliqueness`() {
        // Given
        let upright = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        var slanted = upright
        slanted.setAttribute(.obliqueness(0.25), inCodeUnitRange: 0 ..< 3)

        // When
        let line = slanted.makeSimpleLine(codeUnitRange: 0 ..< 3)
        let uprightLine = upright.makeSimpleLine(codeUnitRange: 0 ..< 3)

        // Then
        #expect(line.runs.first?.obliqueness == 0.25)
        #expect(line != uprightLine)
    }

    @Test func `runs are split by a link and tell it`() throws {
        // Given
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        let other = try #require(URL(string: "https://example.com/another-path"))
        let plain = Typesetter(string: "abcabc", defaultAttributes: [.typeface(typeface)])
        let defaulted = Typesetter(
            string: "abc",
            defaultAttributes: [.typeface(typeface), .link(url)]
        )

        func line(linking address: URL) -> ComposedLine {
            var text = plain
            text.setAttribute(.link(address), inCodeUnitRange: 3 ..< 6)
            return text.makeSimpleLine(codeUnitRange: 0 ..< 6)
        }

        // When
        let linked = line(linking: url)
        let same = line(linking: url)
        let different = line(linking: other)
        let defaultedLine = defaulted.makeSimpleLine(codeUnitRange: 0 ..< 3)

        // Then
        #expect(linked.runs.map { $0.codeUnitRange } == [0 ..< 3, 3 ..< 6])
        #expect(linked.runs.map { $0.link } == [nil, url])
        #expect(linked == same)
        #expect(linked != different)
        #expect(defaultedLine.runs.first?.link == url)
    }

    /// The language and the font features show as other glyphs, which the test fonts lack.
    @Test(arguments: Attribute.Name.allCases.filter { $0 != .language && $0 != .fontFeatures })
    func `every attribute that shows tells frames apart`(name: Attribute.Name) throws {
        // Given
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
            text.setAttributes(base, inCodeUnitRange: 0 ..< text.length)
        }
        var other = text
        let isSet = other.setAttribute(changed, inCodeUnitRange: 0 ..< other.length)
        try #require(isSet)

        // When
        resolver.typesetter = text
        let first = try #require(resolver.makeFrame(codeUnitRange: 0 ..< text.length))
        resolver.typesetter = other
        let second = try #require(resolver.makeFrame(codeUnitRange: 0 ..< other.length))

        // Then
        #expect(first != second)
    }

    @Test func `a default color paints the runs`() {
        // Given
        let text = Typesetter(
            string: "abc",
            defaultAttributes: [.typeface(typeface), .foregroundColor(.red)]
        )

        // When
        let runs = text.makeSimpleLine(codeUnitRange: 0 ..< 3).runs

        // Then
        #expect(runs.first?.foregroundColor == .red)
    }

    @Test func `a replacement is not used as a default`() {
        // Given
        let defaults: [Attribute] = [.typeface(typeface)]

        // When
        let replaced = Typesetter(
            string: "abc",
            defaultAttributes: defaults + [.replacement(Box())]
        )
        let plain = Typesetter(string: "abc", defaultAttributes: defaults)

        // Then
        #expect(replaced == plain)
    }

    @Test func `attributed string follows the edits`() throws {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)
        try #require(text.attributedString.string == "abc")

        // When
        let isAppended = text.append("de")

        // Then
        #expect(isAppended)
        #expect(text.attributedString.string == "abcde")
        #expect(text.attributedString.length == 5)
    }

    @Test func `many attributes are set in one shaping of the paragraph`() throws {
        // Given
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

        // When
        let start = Date()
        let typesetter = Typesetter(text: text, defaultAttributes: defaults)
        let duration = Date().timeIntervalSince(start)

        // Then
        #expect(duration < 5.0)
        #expect(typesetter.length == 16000)
        #expect(typesetter.attribute(.foregroundColor, forCodeUnitAt: 20) != nil)
    }

    private func makeText(_ string: String) -> Typesetter {
        var text = Typesetter(defaultAttributes: [.typeface(typeface), .typeSize(10.0)])
        text.append(string)

        return text
    }

    @Test func `text and attributes are edited in a batch`() {
        // Given
        var text = Typesetter(defaultAttributes: [.typeface(typeface), .typeSize(10.0)])

        // When
        text.beginEditing()
        let isAppended = text.append("abc")
        let isInserted = text.insert("x", atCodeUnitIndex: 1)
        let isInsertedAfterEnd = text.insert("x", atCodeUnitIndex: 9)
        let isReplaced = text.replace(codeUnitRange: 0 ..< 1, with: "yy")

        // A batch takes attributes too, and no line can be made in it.
        let isAttributeSet = text.setAttribute(.backgroundColor(.blue), inCodeUnitRange: 1 ..< 3)
        text.endEditing()

        // Then
        #expect(isAppended)
        #expect(isInserted)
        #expect(!isInsertedAfterEnd)
        #expect(isReplaced)
        #expect(isAttributeSet)
        #expect(text.string == "yyxbc")
        #expect(text.attribute(.backgroundColor, forCodeUnitAt: 1) == .backgroundColor(.blue))
    }

    @Test func `an attribute that was set in a batch is removed`() {
        // Given
        var text = makeText("yyxbc")
        text.beginEditing()
        text.setAttribute(.backgroundColor(.blue), inCodeUnitRange: 1 ..< 3)
        text.endEditing()

        // When
        let isRemoved = text.removeAttribute(.backgroundColor, inCodeUnitRange: 1 ..< 3)

        // Then
        #expect(isRemoved)
        #expect(text.attribute(.backgroundColor, forCodeUnitAt: 1) == nil)
    }

    @Test func `a part of the text is deleted`() {
        // Given
        var text = makeText("yyxbc")

        // When
        let isDeleted = text.delete(inCodeUnitRange: 0 ..< 2)

        // Then
        #expect(isDeleted)
        #expect(text.string == "xbc")
    }

    @Test func `a copy does not follow the edits of the text`() {
        // Given
        var text = makeText("xbc")
        let copy = text

        // When
        text.setString("a")

        // Then
        #expect(copy.string == "xbc")
        #expect(copy.makeSimpleLine(codeUnitRange: 0 ..< 3).codeUnitRange == 0 ..< 3)
    }

    @Test func `the text does not follow the edits of a copy`() {
        // Given
        let text = makeText("xbc")
        var copy = text

        // When
        copy.append("d")

        // Then
        #expect(copy.string == "xbcd")
        #expect(text.string == "xbc")
        #expect(copy.makeSimpleLine(codeUnitRange: 0 ..< 4).codeUnitRange == 0 ..< 4)
    }

    @Test func `a copy shares the text until it is edited`() {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)

        // When
        let copy = text

        // Then
        #expect(text.storage === copy.storage)
    }

    @Test func `the first edit of a shared text copies it`() {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        var text = Typesetter(text: NSAttributedString(string: "abc"), defaultAttributes: defaults)
        let original = text

        // When
        text.append("d")

        // Then
        #expect(!(text.storage === original.storage))
        #expect(text.string == "abcd")
        #expect(original.string == "abc")
        #expect(original.attributedString.string == "abc")
    }

    @Test func `a text that nobody shares is edited in place`() {
        // Given
        var text = makeText("xy")
        let storage = ObjectIdentifier(text.storage)

        // When
        text.append("z")

        // Then
        #expect(ObjectIdentifier(text.storage) == storage)
        #expect(text.string == "xyz")
    }

    @Test func `a copy of an edited text does not follow a new text`() {
        // Given
        var text = makeText("abcd")
        let edited = text

        // When
        text = makeText("xy")
        text.append("z")

        // Then
        #expect(edited.string == "abcd")
    }

    @Test func `a text that can be edited in place is copied if it is shared`() {
        // Given
        let text = makeText("xyz")
        var shared = text

        // When
        shared.append("w")

        // Then
        #expect(!(shared.storage === text.storage))
        #expect(text.string == "xyz")
        #expect(shared.string == "xyzw")
    }

    private func makePartlyRedText() -> Typesetter {
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(
            .foregroundColor,
            value: UIColor.red,
            range: NSRange(location: 3, length: 3)
        )

        return Typesetter(
            text: source,
            defaultAttributes: [.typeface(typeface), .typeSize(10.0)]
        )
    }

    @Test func `a copy is equal to the text`() {
        // Given
        let text = makePartlyRedText()

        // When
        let copy = text

        // Then
        #expect(text == copy)
    }

    @Test func `separate texts of the same string and attributes are equal`() {
        // When
        let text = makePartlyRedText()
        let other = makePartlyRedText()

        // Then
        #expect(!(text.storage === other.storage))
        #expect(text == other)
    }

    @Test func `a copy is not equal to the text after an edit`() {
        // Given
        var text = makePartlyRedText()
        let copy = text

        // When
        text.append("d")

        // Then
        #expect(text != copy)
    }

    @Test func `an edited text is equal to one that is made from the result`() {
        // Given
        var text = makePartlyRedText()
        text.append("d")

        // When
        let other = Typesetter(
            text: text.attributedString,
            defaultAttributes: [.typeface(typeface), .typeSize(10.0)]
        )

        // Then
        #expect(text == other)
    }

    @Test func `texts with other attributes are not equal`() {
        // Given
        var text = makePartlyRedText()
        let other = makePartlyRedText()

        // When
        text.setAttribute(.foregroundColor(.blue), inCodeUnitRange: 0 ..< 1)

        // Then
        #expect(text != other)
    }

    @Test func `texts are equal after the same attribute is set on both`() {
        // Given
        var text = makePartlyRedText()
        var other = makePartlyRedText()

        // When
        text.setAttribute(.foregroundColor(.blue), inCodeUnitRange: 0 ..< 1)
        other.setAttribute(.foregroundColor(.blue), inCodeUnitRange: 0 ..< 1)

        // Then
        #expect(text == other)
    }

    @Test func `another string, length or default attribute makes a difference`() {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let text = Typesetter(string: "abc", defaultAttributes: defaults)

        // When
        let otherString = Typesetter(string: "abd", defaultAttributes: defaults)
        let otherLength = Typesetter(string: "abcd", defaultAttributes: defaults)
        let otherDefaults = Typesetter(
            string: "abc",
            defaultAttributes: [.typeface(typeface), .typeSize(12.0)]
        )

        // Then
        #expect(text != otherString)
        #expect(text != otherLength)
        #expect(text != otherDefaults)
    }

    @Test func `keys that stand for no attribute are not kept`() throws {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]
        let key = NSAttributedString.Key("note")
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(key, value: "mine", range: NSRange(location: 3, length: 3))

        // When
        let noted = Typesetter(text: source, defaultAttributes: defaults)

        // Then
        #expect(noted == Typesetter(string: "abcabc", defaultAttributes: defaults))
        #expect(noted.attributedString.attribute(key, at: 3, effectiveRange: nil) == nil)
    }

    /// Longer than what fits in a tagged pointer.
    private let longURL = URL(string: "https://example.com/a-long-path?query=1")!

    private func makeLinkedText() -> Typesetter {
        var text = Typesetter(string: "abc abc", defaultAttributes: [.typeface(typeface)])
        text.setAttribute(.link(longURL), inCodeUnitRange: 4 ..< 7)

        return text
    }

    @Test func `a link is set and read`() {
        // Given
        var text = Typesetter(string: "abc abc", defaultAttributes: [.typeface(typeface)])

        // When
        let isSet = text.setAttribute(.link(longURL), inCodeUnitRange: 4 ..< 7)

        // Then
        #expect(isSet)
        #expect(text.attribute(.link, forCodeUnitAt: 3) == nil)
        #expect(text.attribute(.link, forCodeUnitAt: 4) == .link(longURL))
    }

    @Test func `a link moves with its text`() {
        // Given
        var text = makeLinkedText()

        // When
        let isInserted = text.insert("cab ", atCodeUnitIndex: 0)

        // Then
        #expect(isInserted)
        #expect(text.attribute(.link, forCodeUnitAt: 7) == nil)
        #expect(text.attribute(.link, forCodeUnitAt: 8) == .link(longURL))
    }

    @Test func `text that is typed right after a link is a part of it`() {
        // Given
        var text = makeLinkedText()

        // When
        let isAppended = text.append("c")

        // Then
        #expect(isAppended)
        #expect(text.attribute(.link, forCodeUnitAt: text.length - 1) == .link(longURL))
    }

    @Test func `a link is removed`() {
        // Given
        var text = makeLinkedText()

        // When
        let isRemoved = text.removeAttribute(.link, inCodeUnitRange: 0 ..< text.length)

        // Then
        #expect(isRemoved)
        #expect(text.attribute(.link, forCodeUnitAt: 4) == nil)
    }

    @Test func `links are compared by their URL`() throws {
        // Given
        let defaults: [Attribute] = [.typeface(typeface)]

        func linked(_ address: String) throws -> Typesetter {
            var text = Typesetter(string: "abc", defaultAttributes: defaults)
            text.setAttribute(.link(try #require(URL(string: address))), inCodeUnitRange: 0 ..< 3)
            return text
        }

        // When
        let first = try linked("https://example.com/a-long-path")
        let same = try linked("https://example.com/a-long-path")
        let other = try linked("https://example.com/another-path")
        let unlinked = Typesetter(string: "abc", defaultAttributes: defaults)

        // Then
        #expect(first == same)
        #expect(first != other)
        #expect(first != unlinked)
    }

    /// Makes a string with a link that is given as a URL in its first half, and as a string in its
    /// second one.
    private func makeLinkedSource(_ url: URL) -> NSAttributedString {
        let source = NSMutableAttributedString(string: "abcabc")
        source.addAttribute(.link, value: url, range: NSRange(location: 0, length: 3))
        source.addAttribute(
            .link,
            value: url.absoluteString,
            range: NSRange(location: 3, length: 3)
        )

        return source
    }

    @Test func `a link is converted from an attributed string`() {
        // Given
        let source = makeLinkedSource(longURL)

        // When
        let text = Typesetter(text: source, defaultAttributes: [.typeface(typeface)])

        // Then
        #expect(text.attribute(.link, forCodeUnitAt: 0) == .link(longURL))
        #expect(text.attribute(.link, forCodeUnitAt: 3) == .link(longURL))
    }

    @Test func `a link is converted to an attributed string`() {
        // Given
        let text = Typesetter(
            text: makeLinkedSource(longURL),
            defaultAttributes: [.typeface(typeface)]
        )

        // When
        var range = NSRange()
        let value = text.attributedString.attribute(
            .link,
            at: 0,
            longestEffectiveRange: &range,
            in: NSRange(location: 0, length: 6)
        )

        // Then
        #expect((value as? URL) == longURL)
        #expect(range == NSRange(location: 0, length: 6))
    }

    @Test func `a link is read once its typesetter is gone`() throws {
        // Given
        let url = try #require(URL(string: "https://example.com/a-long-path"))
        var original: Typesetter? = Typesetter(string: "abc", defaultAttributes: [.typeface(typeface)])
        original?.setAttribute(
            .link(try #require(URL(string: url.absoluteString))),
            inCodeUnitRange: 0 ..< 3
        )

        // When
        let copy = try #require(original)
        original = nil

        // Then
        #expect(copy.attribute(.link, forCodeUnitAt: 0) == .link(url))
    }

    private func makeReplacedText(_ box: Box) -> Typesetter {
        let source = NSMutableAttributedString(string: "a\u{FFFC}b")
        source.addAttribute(.replacement, value: box, range: NSRange(location: 1, length: 1))

        return Typesetter(
            text: source,
            defaultAttributes: [.typeface(typeface), .typeSize(10.0)]
        )
    }

    @Test func `separate texts of the same replacement are equal however they were built`() {
        // Given
        let box = Box()

        // When
        let first = makeReplacedText(box)
        let same = makeReplacedText(box)
        var built = makeText("a\u{FFFC}b")
        built.setAttribute(.replacement(box), inCodeUnitRange: 1 ..< 2)

        // Then
        #expect(first == same)
        #expect(first == built)
    }

    @Test func `another replacement makes a difference`() {
        // Given
        let text = makeReplacedText(Box())
        var other = text

        // When
        other.setAttribute(.replacement(Box()), inCodeUnitRange: 1 ..< 2)

        // Then
        #expect(text != other)
    }

    @Test func `nothing keeps a replacement once its texts are gone`() async throws {
        // Given
        weak var weakBox: Box?

        autoreleasepool {
            let box = Box()
            weakBox = box

            let text = makeReplacedText(box)
            var built = makeText("a\u{FFFC}b")
            built.setAttribute(.replacement(box), inCodeUnitRange: 1 ..< 2)
            var other = built
            other.setAttribute(.replacement(Box()), inCodeUnitRange: 1 ..< 2)

            // The texts are compared, as that must not keep the replacement either.
            _ = text == built
            _ = built == other
        }

        // When
        // The replacement manager can hold the replacement for a moment, when a test that runs at
        // the same time makes it sweep.
        for _ in 0 ..< 500 where weakBox != nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        // Then
        #expect(weakBox == nil)
    }

    @Test func `default colors are compared`() {
        // Given
        let defaults: [Attribute] = [.typeface(typeface), .typeSize(10.0)]

        // When
        let plain = Typesetter(string: "abc", defaultAttributes: defaults)
        let colored = Typesetter(
            string: "abc",
            defaultAttributes: defaults + [.foregroundColor(.red)]
        )

        // Then
        #expect(plain != colored)
    }

    @Test func `attributes are set in a batch that is over when the call returns`() {
        // Given
        var text = makeText(String(repeating: "abc ", count: 100))
        let range = 0 ..< text.length

        // When
        text.setAttributes(
            [.foregroundColor(.red), .underline(true), .headIndent(20.0)],
            inCodeUnitRange: range
        )

        // Then
        #expect(!text.storage.isEditing)
        #expect(text.attribute(.foregroundColor, forCodeUnitAt: 0) == .foregroundColor(.red))
        #expect(text.attribute(.headIndent, forCodeUnitAt: 0) == .headIndent(20.0))
    }

    @Test func `a paragraph attribute is removed from the whole paragraph`() {
        // Given
        var text = makeText(String(repeating: "abc ", count: 100))

        // Core removes a paragraph attribute from whole paragraphs only, so the range is all of it.
        let range = 0 ..< text.length
        text.setAttributes(
            [.foregroundColor(.red), .underline(true), .headIndent(20.0)],
            inCodeUnitRange: range
        )

        // When
        text.removeAttribute(.headIndent, inCodeUnitRange: range)

        // Then
        #expect(text.attribute(.headIndent, forCodeUnitAt: 0) == nil)
    }

    @Test func `a batch of the caller stays open after attributes are set in it`() {
        // Given
        var text = makeText(String(repeating: "abc ", count: 100))
        text.beginEditing()

        // When
        text.setAttributes(
            [.foregroundColor(.blue), .lineSpacing(4.0)],
            inCodeUnitRange: 0 ..< text.length
        )

        // Then
        #expect(text.storage.isEditing)
        text.endEditing()
    }

    @Test func `a batch of the caller is over when the caller ends it`() {
        // Given
        var text = makeText(String(repeating: "abc ", count: 100))
        text.beginEditing()
        text.setAttributes(
            [.foregroundColor(.blue), .lineSpacing(4.0)],
            inCodeUnitRange: 0 ..< text.length
        )

        // When
        text.endEditing()

        // Then
        #expect(!text.storage.isEditing)
        #expect(text.attribute(.foregroundColor, forCodeUnitAt: 0) == .foregroundColor(.blue))
        #expect(text.makeSimpleLine(codeUnitRange: 0 ..< 10).codeUnitRange == 0 ..< 10)
    }

    @Test func `resolver keeps the text that it was given`() throws {
        // Given
        var text = makeText("abc")
        let resolver = FrameResolver()
        resolver.typesetter = text
        resolver.frameWidth = 10000.0
        resolver.frameHeight = 10000.0

        // When
        // The resolver shares the text, so the edit goes to a copy of it.
        text.append("abc")
        let frame = try #require(resolver.makeFrame(codeUnitRange: 0 ..< 3))

        // Then
        #expect(text.string == "abcabc")
        #expect(resolver.typesetter.string == "abc")
        #expect(frame.codeUnitRange == 0 ..< 3)
    }

    private func makeStyledSource() -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.headIndent = 20

        return NSAttributedString(string: "abc", attributes: [.paragraphStyle: style])
    }

    @Test func `a paragraph style is converted to attributes`() {
        // Given
        let source = makeStyledSource()

        // When
        let text = Typesetter(text: source, defaultAttributes: [])

        // Then
        #expect(text.attribute(.textAlignment, forCodeUnitAt: 0) == .textAlignment(.center))
        #expect(text.attribute(.headIndent, forCodeUnitAt: 0) == .headIndent(20.0))
        #expect(text.attribute(.lineSpacing, forCodeUnitAt: 0) == nil)
    }

    @Test func `a paragraph style is converted back from attributes`() throws {
        // Given
        let text = Typesetter(text: makeStyledSource(), defaultAttributes: [])

        // When
        let value = text.attributedString.attribute(.paragraphStyle, at: 0, effectiveRange: nil)

        // Then
        let style = try #require(value as? NSParagraphStyle)
        #expect(style.alignment == .center)
        #expect(style.headIndent == 20)
    }

    @Test func `boundaries are found in both directions`() {
        // Given
        // No typeface is needed to find where the words and the paragraphs are.
        let text = Typesetter(string: "Hello, world\nbye", defaultAttributes: [])

        // When
        let wordEnd = text.findBoundary(fromCodeUnitIndex: 0, type: .word, direction: .forward)
        let wordStart = text.findBoundary(fromCodeUnitIndex: 12, type: .word, direction: .backward)
        let paragraphStart = text.findBoundary(
            fromCodeUnitIndex: 14,
            type: .paragraph,
            direction: .backward
        )
        let afterEnd = text.findBoundary(
            fromCodeUnitIndex: 16,
            type: .grapheme,
            direction: .forward
        )

        // Then
        #expect(wordEnd == 5)
        #expect(wordStart == 7)
        #expect(paragraphStart == 13)
        #expect(afterEnd == nil)
    }

    @Test func `the boundary range at an index is the word or paragraph around it`() {
        // Given
        let text = Typesetter(string: "Hello, world\nbye", defaultAttributes: [])

        // When
        let word = text.boundaryRange(forCodeUnitAt: 1, type: .word)
        let paragraph = text.boundaryRange(forCodeUnitAt: 12, type: .paragraph)
        let atEnd = text.boundaryRange(forCodeUnitAt: 16, type: .word)
        let outOfText = text.boundaryRange(forCodeUnitAt: 17, type: .word)

        // Then
        #expect(word == 0 ..< 5)
        #expect(paragraph == 0 ..< 13)
        #expect(atEnd == 16 ..< 16)
        #expect(outOfText == nil)
    }

    @Test func `missing typeface`() {
        // Given
        // A text without a typeface can be made, but its lines cannot.
        var text = Typesetter(defaultAttributes: [])

        // When
        text.append("abc")

        // Then
        #expect(text.string == "abc")
        #expect(text.findBoundary(fromCodeUnitIndex: 0, type: .grapheme, direction: .forward) == 1)
    }

    @Test func `the default attributes can be left out`() {
        // Given
        let source = NSAttributedString(
            string: "abc",
            attributes: [.typeface: typeface, .typeSize: CGFloat(20.0)]
        )

        // When
        let empty = Typesetter()
        let plain = Typesetter(string: "abc")
        let attributed = Typesetter(text: source)

        // Then
        #expect(empty.defaultAttributes.isEmpty)
        #expect(plain.string == "abc")
        #expect(attributed.makeSimpleLine(codeUnitRange: 0 ..< 3).width > 0.0)
    }
}
