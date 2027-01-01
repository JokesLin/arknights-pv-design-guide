import AppKit
import CoreText
import Foundation

// Directly loads a local .otf/.ttf font file via macOS CoreText without installing it system-wide,
// and emits normalized 0..100 SVG path strings keyed by character for Remotion / WebGL / Canvas motion graphics.

func printUsage() {
    let msg = """
    Usage:
      swift extract_sourcehan_glyphs.swift <font_path> <output_json_path> --text "<chars>" [--preserve-aspect] [--with-metrics]
      swift extract_sourcehan_glyphs.swift <font_path> <output_json_path> --file <utf8_text_file> [--preserve-aspect] [--with-metrics]

    Options:
      --text <string>     Characters to extract into SVG paths
      --file <path>       UTF-8 text file whose unique non-whitespace characters will be extracted
      --preserve-aspect   Scale X and Y uniformly inside 0..100 (centered) so narrow/flat glyphs like '1', 'I', '-' are not stretched
      --with-metrics      Emit { d, width, height, advance, minX, minY } normalized to a 100-unit em-box for accurate baseline layout
      -h, --help          Show this help message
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
let extraFlags = Set(args.dropFirst(5))
let preserveAspect = extraFlags.contains("--preserve-aspect")
let withMetrics = extraFlags.contains("--with-metrics")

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
let emSize: CGFloat = 1000.0
let font = CTFontCreateWithFontDescriptor(desc, emSize, nil)
let ascent = CTFontGetAscent(font)

func round1(_ a: CGFloat) -> Double {
    Double((a * 10).rounded()) / 10.0
}

func num(_ a: CGFloat) -> String {
    let b = Int((a * 10).rounded())
    if b % 10 == 0 { return String(b / 10) }
    return String(Double(b) / 10.0)
}

func buildPathString(_ path: CGPath, mapPoint: (CGPoint) -> String) -> String {
    var s = ""
    path.applyWithBlock { e in
        let p = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint: s += "M" + mapPoint(p[0])
        case .addLineToPoint: s += "L" + mapPoint(p[0])
        case .addQuadCurveToPoint: s += "Q" + mapPoint(p[0]) + " " + mapPoint(p[1])
        case .addCurveToPoint: s += "C" + mapPoint(p[0]) + " " + mapPoint(p[1]) + " " + mapPoint(p[2])
        case .closeSubpath: s += "Z"
        @unknown default: break
        }
    }
    return s
}

func extractGlyph(_ char: Character) -> (path: CGPath, bounds: CGRect, advance: CGFloat)? {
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
    var adv = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &adv, 1)
    return (path, r, adv.width)
}

func renderPath(_ char: Character) -> String? {
    guard let (path, r, _) = extractGlyph(char) else { return nil }
    if preserveAspect {
        let scale = 100.0 / max(r.width, r.height)
        let offsetX = (100.0 - r.width * scale) / 2.0
        let offsetY = (100.0 - r.height * scale) / 2.0
        return buildPathString(path) { a in
            num((a.x - r.minX) * scale + offsetX) + " " + num((r.maxY - a.y) * scale + offsetY)
        }
    }
    return buildPathString(path) { a in
        num((a.x - r.minX) / r.width * 100) + " " + num((r.maxY - a.y) / r.height * 100)
    }
}

func renderWithMetrics(_ char: Character) -> [String: Any]? {
    guard let (path, r, advance) = extractGlyph(char) else { return nil }
    let scale = 100.0 / emSize
    let d: String
    if preserveAspect {
        let fitScale = 100.0 / max(r.width, r.height)
        let offsetX = (100.0 - r.width * fitScale) / 2.0
        let offsetY = (100.0 - r.height * fitScale) / 2.0
        d = buildPathString(path) { a in
            num((a.x - r.minX) * fitScale + offsetX) + " " + num((r.maxY - a.y) * fitScale + offsetY)
        }
    } else {
        // Em-box coordinates: y=0 at typographic ascender, y=ascent*scale at baseline
        d = buildPathString(path) { a in
            num(a.x * scale) + " " + num((ascent - a.y) * scale)
        }
    }
    return [
        "d": d,
        "width": round1(r.width * scale),
        "height": round1(r.height * scale),
        "advance": round1(advance * scale),
        "minX": round1(r.minX * scale),
        "minY": round1((ascent - r.maxY) * scale),
    ]
}

let uniqueChars = Set(sourceText.filter { !$0.isWhitespace && !$0.isNewline })
let data: Data
let extractedCount: Int

if withMetrics {
    var table = [String: [String: Any]]()
    for ch in uniqueChars {
        if let entry = renderWithMetrics(ch) {
            table[String(ch)] = entry
        }
    }
    extractedCount = table.count
    data = try JSONSerialization.data(withJSONObject: table, options: [.sortedKeys])
} else {
    var table = [String: String]()
    for ch in uniqueChars {
        if let d = renderPath(ch) {
            table[String(ch)] = d
        }
    }
    extractedCount = table.count
    data = try JSONSerialization.data(withJSONObject: table, options: [.sortedKeys])
}

try data.write(to: URL(fileURLWithPath: outPath))
print("Extracted \(extractedCount) glyphs from \(URL(fileURLWithPath: fontPath).lastPathComponent) -> \(URL(fileURLWithPath: outPath).lastPathComponent)")
