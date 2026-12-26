import AppKit
import CoreText
import Foundation

// Directly loads a local .otf/.ttf font file via macOS CoreText without installing it system-wide,
// and emits normalized 0..100 SVG path strings keyed by character for Remotion / WebGL / Canvas motion graphics.

func printUsage() {
    let msg = """
    Usage:
      swift extract_sourcehan_glyphs.swift <font_path> <output_json_path> --text "<chars>"
      swift extract_sourcehan_glyphs.swift <font_path> <output_json_path> --file <utf8_text_file>

    Options:
      --text <string>   Characters to extract into SVG paths
      --file <path>     UTF-8 text file whose unique non-whitespace characters will be extracted
      -h, --help        Show this help message
    """
    fputs(msg + "\n", stderr)
}

let args = CommandLine.arguments
if args.contains("-h") || args.contains("--help") {
    printUsage()
    exit(0)
}

guard args.count >= 5 else {
    printUsage()
    exit(1)
}

let fontPath = args[1]
let outPath = args[2]
let mode = args[3]
let payload = args[4]

let sourceText: String
switch mode {
case "--text":
    sourceText = payload
case "--file":
    do {
        sourceText = try String(contentsOfFile: payload, encoding: .utf8)
    } catch {
        fputs("Failed to read text file \(payload): \(error)\n", stderr)
        exit(2)
    }
default:
    fputs("Unknown option: \(mode)\n", stderr)
    printUsage()
    exit(1)
}

let fontURL = URL(fileURLWithPath: fontPath) as CFURL
guard let descs = CTFontManagerCreateFontDescriptorsFromURL(fontURL) as? [CTFontDescriptor],
      let desc = descs.first else {
    fputs("Failed to load font descriptor from \(fontPath)\n", stderr)
    exit(2)
}
let font = CTFontCreateWithFontDescriptor(desc, 1000.0, nil)

func num(_ a: CGFloat) -> String {
    let b = Int((a * 10).rounded())
    if b % 10 == 0 { return String(b / 10) }
    return String(Double(b) / 10.0)
}

func render(_ char: Character) -> String? {
    let line = CTLineCreateWithAttributedString(NSAttributedString(
        string: String(char),
        attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
    ))
    guard let run = (CTLineGetGlyphRuns(line) as? [CTRun])?.first else { return nil }
    var glyph = CGGlyph()
    CTRunGetGlyphs(run, CFRangeMake(0, 1), &glyph)
    guard glyph != 0, let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return nil }
    let r = path.boundingBoxOfPath
    guard r.width > 0 && r.height > 0 else { return nil }
    func xy(_ a: CGPoint) -> String {
        num((a.x - r.minX) / r.width * 100) + " " + num((r.maxY - a.y) / r.height * 100)
    }
    var s = ""
    path.applyWithBlock { e in
        let p = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint: s += "M" + xy(p[0])
        case .addLineToPoint: s += "L" + xy(p[0])
        case .addQuadCurveToPoint: s += "Q" + xy(p[0]) + " " + xy(p[1])
        case .addCurveToPoint: s += "C" + xy(p[0]) + " " + xy(p[1]) + " " + xy(p[2])
        case .closeSubpath: s += "Z"
        @unknown default: break
        }
    }
    return s
}

var table = [String: String]()
let uniqueChars = Set(sourceText.filter { !$0.isWhitespace && !$0.isNewline })
for ch in uniqueChars {
    if let d = render(ch) {
        table[String(ch)] = d
    }
}

let data = try JSONSerialization.data(withJSONObject: table, options: [.sortedKeys])
try data.write(to: URL(fileURLWithPath: outPath))
print("Extracted \(table.count) glyphs from \(URL(fileURLWithPath: fontPath).lastPathComponent) -> \(URL(fileURLWithPath: outPath).lastPathComponent)")
