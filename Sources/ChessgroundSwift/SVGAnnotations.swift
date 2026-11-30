import SwiftUI
import SwiftDraw

public enum ChessgroundGlyphs {
    public static let svg: [String: String] = {
        guard let url = Bundle.module.url(forResource: "glyphs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let result = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return result
    }()
}

struct SVGAnnotations: View {
    let shapes: [DrawShape]
    let ground: Chessground
    let bounds: CGRect

    var body: some View {
        let content = markup
        if !content.isEmpty, let svg = NativeSVGRenderer.image(markup: content, size: bounds.size) {
            SVGView(svg: svg)
                .resizable()
                .frame(width: bounds.width, height: bounds.height)
                .accessibilityHidden(true)
        }
    }

    private var markup: String {
        let cell = bounds.width / 8
        return shapes.map { shape in
            var result = ""
            if let svg = shape.customSVG {
                var center = ground.center(of: svg.center == .origin ? shape.origin : (shape.destination ?? shape.origin), in: bounds)
                if svg.center == .label {
                    if shape.destination != nil {
                        let origin = ground.center(of: shape.origin, in: bounds)
                        let angle = atan2(center.y - origin.y, center.x - origin.x)
                        center.x -= cos(angle) * cell * 33 / 64
                        center.y -= sin(angle) * cell * 33 / 64
                    }
                }
                result += wrap(svg.html, center: center, cell: cell)
            }
            if let glyph = shape.glyph, let svg = ChessgroundGlyphs.svg[glyph] {
                var center = ground.center(of: shape.origin, in: bounds)
                center.x -= CGFloat(max(0, shape.glyphStack)) * cell * 0.28
                result += wrap(svg, center: center, cell: cell)
            }
            return result
        }.joined()
    }

    private func wrap(_ svg: String, center: CGPoint, cell: CGFloat) -> String {
        "<svg x='\(center.x - cell / 2)' y='\(center.y - cell / 2)' width='\(cell)' height='\(cell)' viewBox='0 0 100 100' overflow='visible'>\(svg)</svg>"
    }
}

@MainActor
internal enum NativeSVGRenderer {
    private final class Entry: NSObject {
        let svg: SVG
        init(_ svg: SVG) { self.svg = svg }
    }
    private static let cache: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        cache.countLimit = 128
        return cache
    }()

    static func image(markup: String, size: CGSize) -> SVG? {
        guard size.width > 0, size.height > 0 else { return nil }
        let document = "<svg xmlns='http://www.w3.org/2000/svg' width='\(size.width)' height='\(size.height)' viewBox='0 0 \(size.width) \(size.height)'>\(markup)</svg>"
        let key = document as NSString
        if let entry = cache.object(forKey: key) { return entry.svg }
        guard let svg = SVG(data: Data(document.utf8)) else { return nil }
        cache.setObject(Entry(svg), forKey: key)
        return svg
    }
}
