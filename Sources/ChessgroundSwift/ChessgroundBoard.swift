import SwiftUI

public struct ChessgroundBoard: View {
    @ObservedObject public var ground: Chessground
    public var lightSquare: Color
    public var darkSquare: Color
    public var pieceFont: Font?
    public var pieceContent: ((Piece, CGFloat) -> AnyView)?
    public var squareContent: ((Square, Bool, CGFloat) -> AnyView)?
    public var customShapeContent: ((DrawShape, CGFloat) -> AnyView)?

    @State private var gestureOrigin: Square?
    @State private var dragPoint: CGPoint?
    #if os(iOS)
    @State private var touchDrawingActive = false
    @State private var touchDrawingOrigin: Square?
    #endif

    public init(_ ground: Chessground,
                lightSquare: Color = Color(red: 0.86, green: 0.88, blue: 0.89),
                darkSquare: Color = Color(red: 0.44, green: 0.53, blue: 0.69),
                pieceFont: Font? = nil,
                pieceContent: ((Piece, CGFloat) -> AnyView)? = nil,
                squareContent: ((Square, Bool, CGFloat) -> AnyView)? = nil,
                customShapeContent: ((DrawShape, CGFloat) -> AnyView)? = nil) {
        self.ground = ground
        self.lightSquare = lightSquare
        self.darkSquare = darkSquare
        self.pieceFont = pieceFont
        self.pieceContent = pieceContent
        self.squareContent = squareContent
        self.customShapeContent = customShapeContent
    }

    public var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            ZStack(alignment: .topLeading) {
                boardSquares(side: side)
                if ground.drawingVisible {
                    drawingLayer(bounds: bounds, below: true)
                    customShapeLayer(bounds: bounds, below: true)
                }
                pieceLayer(side: side, bounds: bounds)
                if ground.drawingVisible {
                    drawingLayer(bounds: bounds, below: false)
                    customShapeLayer(bounds: bounds, below: false)
                }
                if let origin = gestureOrigin, let point = dragPoint,
                   ground.draggableEnabled, ground.showDragGhost,
                   let piece = ground.pieces[origin] {
                    pieceView(piece, cell: side / 8)
                        .position(point)
                        .allowsHitTesting(false)
                }
                if !ground.viewOnly {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                            .onChanged { value in
                                if gestureOrigin == nil {
                                    gestureOrigin = ground.square(at: value.startLocation, in: bounds)
                                    if let gestureOrigin { ground.clearShapesForBoardPress(at: gestureOrigin) }
                                }
                                if let gestureOrigin, ground.canDrag(gestureOrigin),
                                   hypot(value.translation.width, value.translation.height) >= ground.dragDistance {
                                    dragPoint = value.location
                                }
                            }
                            .onEnded { value in
                                var transaction = Transaction()
                                // A dragged piece has already followed the pointer. Commit its
                                // position and remove the drag preview without animating again.
                                // disablesAnimations also overrides the piece layer's implicit animations.
                                transaction.disablesAnimations = dragPoint != nil
                                withTransaction(transaction) {
                                    defer { gestureOrigin = nil; dragPoint = nil }
                                    #if os(iOS)
                                    if touchDrawingActive { return }
                                    #endif
                                    guard let origin = gestureOrigin else { return }
                                    if !ground.canDrag(origin) {
                                        ground.selectSquare(origin)
                                        return
                                    }
                                    guard let destination = ground.square(at: value.location, in: bounds) else {
                                        if ground.deleteOnDropOff, dragPoint != nil {
                                            ground.setPieces([origin: nil])
                                        }
                                        return
                                    }
                                    if origin == destination || dragPoint == nil {
                                        ground.selectSquare(destination)
                                    } else if !ground.userMove(origin, destination) {
                                        ground.selectSquare(destination)
                                    }
                                }
                            })
                        #if os(iOS)
                        .simultaneousGesture(touchDrawingGesture(bounds: bounds))
                        #endif
                }
                #if os(macOS)
                if ground.drawingEnabled && !ground.viewOnly {
                    RightDrawingOverlay(ground: ground)
                }
                #endif
            }
            .frame(width: side, height: side)
            .dropDestination(for: String.self) { payloads, point in
                guard !ground.viewOnly,
                      let payload = payloads.first,
                      let piece = ChessgroundExternalPiece.decode(payload),
                      let square = ground.square(at: point, in: bounds) else { return false }
                return ground.dropExternalPiece(piece, at: square)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Chessboard")
        }
        .aspectRatio(1, contentMode: .fit)
    }

    #if os(iOS)
    private func touchDrawingGesture(bounds: CGRect) -> some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
            .onChanged { phase in
                guard ground.drawingEnabled else { return }
                if case .second(true, let drag?) = phase {
                    if touchDrawingOrigin == nil {
                        touchDrawingOrigin = ground.square(at: drag.startLocation, in: bounds)
                    }
                    guard let origin = touchDrawingOrigin else { return }
                    touchDrawingActive = true
                    let destination = ground.defaultSnapToValidMove
                        ? ground.snappedSquare(from: origin, at: drag.location, in: bounds)
                        : ground.square(at: drag.location, in: bounds)
                    ground.setDrawingPreview(.init(origin: origin,
                                                   destination: destination == origin ? nil : destination,
                                                   brush: "green"))
                }
            }
            .onEnded { phase in
                defer {
                    touchDrawingActive = false
                    touchDrawingOrigin = nil
                    ground.setDrawingPreview(nil)
                }
                guard case .second(true, let drag?) = phase,
                      let origin = touchDrawingOrigin else { return }
                let destination = ground.defaultSnapToValidMove
                    ? ground.snappedSquare(from: origin, at: drag.location, in: bounds)
                    : ground.square(at: drag.location, in: bounds)
                guard let destination else { return }
                ground.toggleShape(origin: origin,
                                   destination: origin == destination ? nil : destination)
            }
    }
    #endif

    @ViewBuilder
    private func boardSquares(side: CGFloat) -> some View {
        let cell = side / 8
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { column in
                        let file = ground.orientation == .white ? column : 7 - column
                        let rank = ground.orientation == .white ? 7 - row : row
                        let square = Square(file: file, rank: rank)!
                        let isLight = (file + rank).isMultiple(of: 2) == false
                        let base = isLight ? lightSquare : darkSquare
                        ZStack {
                            if let squareContent {
                                squareContent(square, isLight, cell)
                            } else {
                                base
                            }
                            highlight(for: square)
                            if ground.showDestinations, let selected = ground.selected,
                               ground.canMove(selected, square) {
                                Circle().fill(Color(hex: "#14551e").opacity(0.5))
                                    .frame(width: cell * 0.311, height: cell * 0.311)
                            } else if ground.showPremoveDestinations, let selected = ground.selected,
                                      ground.premoveDestinations(from: selected).contains(square) {
                                Circle().fill(Color(hex: "#141e55").opacity(0.5))
                                    .frame(width: cell * 0.311, height: cell * 0.311)
                            }
                        }
                        .overlay(alignment: ground.ranksPosition == .left ? .topLeading : .topTrailing) {
                            if ground.coordinates && (column == (ground.ranksPosition == .left ? 0 : 7) || ground.coordinatesOnSquares) {
                                Text(String(rank + 1))
                                    .font(.system(size: max(9, cell * 0.14), weight: .semibold))
                                    .foregroundStyle(isLight ? darkSquare : lightSquare)
                                    .padding(2)
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if ground.coordinates && (row == 7 || ground.coordinatesOnSquares) {
                                Text(String(UnicodeScalar(file + 97)!))
                                    .font(.system(size: max(9, cell * 0.14), weight: .semibold))
                                    .foregroundStyle(isLight ? darkSquare : lightSquare)
                                    .padding(2)
                            }
                        }
                        .frame(width: cell, height: cell)
                        .accessibilityLabel("\(square.description) \(ground.pieces[square].map { "\($0.color.rawValue) \($0.role.rawValue)" } ?? "empty")")
                    }
                }
            }
        }
    }

    private func pieceLayer(side: CGFloat, bounds: CGRect) -> some View {
        ForEach(placements) { placement in
            if !(gestureOrigin == placement.square && dragPoint != nil) {
                pieceView(placement.piece, cell: side / 8)
                    .position(ground.center(of: placement.square, in: bounds))
                    .transition(.opacity)
                    .animation(ground.animationEnabled ? .easeInOut(duration: ground.animationDuration) : nil,
                               value: placement.square)
                    .allowsHitTesting(false)
            }
        }
        .animation(ground.animationEnabled ? .easeOut(duration: ground.animationDuration) : nil,
                   value: ground.pieceIDs)
    }

    private struct Placement: Identifiable {
        let id: UUID
        let square: Square
        let piece: Piece
    }

    private var placements: [Placement] {
        ground.pieceIDs.compactMap { square, id in
            ground.pieces[square].map { Placement(id: id, square: square, piece: $0) }
        }.sorted { $0.square.description < $1.square.description }
    }

    @ViewBuilder
    private func pieceView(_ piece: Piece, cell: CGFloat) -> some View {
        if let pieceContent {
            pieceContent(piece, cell)
        } else {
            #if os(macOS)
            if let image = CburnettPieces.image(for: piece) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: cell * 0.9, height: cell * 0.9)
            } else {
                Text(piece.unicodeSymbol)
                    .font(pieceFont ?? .system(size: cell * 0.78))
                    .foregroundStyle(.primary)
            }
            #elseif os(iOS)
            if let image = CburnettPieces.image(for: piece) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: cell * 0.9, height: cell * 0.9)
            } else {
                Text(piece.unicodeSymbol)
                    .font(pieceFont ?? .system(size: cell * 0.78))
                    .foregroundStyle(.primary)
            }
            #endif
        }
    }

    @ViewBuilder
    private func highlight(for square: Square) -> some View {
        if ground.exploding.contains(square) {
            Color.orange.opacity(0.75)
        } else if ground.selected == square {
            Color(hex: "#14551e").opacity(0.5)
        } else if ground.highlightCheck && ground.check == square {
            RadialGradient(colors: [.red.opacity(0.8), .red.opacity(0.15), .clear],
                           center: .center, startRadius: 0, endRadius: 32)
        } else if ground.currentPremove.map({ $0.origin == square || $0.destination == square }) == true {
            Color(hex: "#141e55").opacity(0.5)
        } else if ground.highlightLastMove && ground.lastMove?.contains(square) == true {
            Color(hex: "#9bc700").opacity(0.41)
        } else if ground.customHighlights[square] != nil {
            Color.yellow.opacity(0.25)
        }
    }

    private func drawingLayer(bounds: CGRect, below: Bool) -> some View {
        Canvas { context, _ in
            for shape in (ground.autoShapes + ground.shapes + [ground.drawingPreview].compactMap { $0 })
                where shape.below == below && shape.customID == nil {
                let origin = ground.center(of: shape.origin, in: bounds)
                if let brushName = shape.brush {
                    let brush = ground.brushes[brushName] ?? DrawBrush(color: "#15781B")
                    let current = shape == ground.drawingPreview
                    let color = Color(hex: brush.color).opacity(brush.opacity * (current ? 0.9 : 1))
                    let width = CGFloat(shape.lineWidth ?? brush.lineWidth) * bounds.width / 512 * (current ? 0.85 : 1)
                    if let destination = shape.destination {
                        let target = ground.center(of: destination, in: bounds)
                        let angle = atan2(target.y - origin.y, target.x - origin.x)
                        let margin = bounds.width * 10 / 512
                        let end = CGPoint(x: target.x - cos(angle) * margin, y: target.y - sin(angle) * margin)
                        var path = Path()
                        path.move(to: origin)
                        path.addLine(to: end)
                        if let highlightColor = shape.highlightColor {
                            context.stroke(path, with: .color(Color(hex: highlightColor)),
                                           style: StrokeStyle(lineWidth: width + 4, lineCap: .round))
                        }
                        context.stroke(path, with: .color(color),
                                       style: StrokeStyle(lineWidth: width, lineCap: .round))
                        func arrowPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                            CGPoint(x: end.x + x * cos(angle) - y * sin(angle),
                                    y: end.y + x * sin(angle) + y * cos(angle))
                        }
                        var head = Path()
                        head.move(to: arrowPoint(0.95 * width, 0))
                        head.addLine(to: arrowPoint(-2.05 * width, -2 * width))
                        head.addLine(to: arrowPoint(-2.05 * width, 2 * width))
                        head.closeSubpath()
                        context.fill(head, with: .color(color))
                    } else {
                        let radius = bounds.width / 8 * (0.5 - 2.0 / 64)
                        let circle = Path(ellipseIn: CGRect(x: origin.x - radius, y: origin.y - radius,
                                                            width: radius * 2, height: radius * 2))
                        context.stroke(circle, with: .color(color), lineWidth: bounds.width / 8 * (current ? 3 : 4) / 64)
                    }
                }
                if let label = shape.label {
                    let text = Text(label)
                        .font(.system(size: bounds.width / 35, weight: .bold))
                        .foregroundColor(Color(hex: shape.labelColor ?? "#ffffff"))
                    context.draw(text, at: ground.center(of: shape.destination ?? shape.origin, in: bounds))
                }

            }
        }
        .opacity(below ? 1 : 0.6)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func customShapeLayer(bounds: CGRect, below: Bool) -> some View {
        let annotations = (ground.autoShapes + ground.shapes).filter { $0.below == below }
        ForEach(Array(annotations.enumerated()), id: \.offset) { _, shape in
            if let piece = shape.piece {
                pieceView(piece, cell: bounds.width / 8 * max(0, shape.pieceScale))
                    .opacity(0.3)
                    .position(ground.center(of: shape.origin, in: bounds))
                    .allowsHitTesting(false)
            }
        }
        SVGAnnotations(shapes: annotations, ground: ground, bounds: bounds)
            .allowsHitTesting(false)
        if let customShapeContent {
            let shapes = (ground.autoShapes + ground.shapes).filter { $0.below == below && $0.customID != nil }
            ForEach(Array(shapes.enumerated()), id: \.offset) { _, shape in
                customShapeContent(shape, bounds.width / 8)
                    .position(ground.center(of: shape.destination ?? shape.origin, in: bounds))
                    .allowsHitTesting(false)
            }
        }
    }

}

public struct ChessgroundExternalPiece: View {
    public let piece: Piece
    public init(_ piece: Piece) { self.piece = piece }

    public var body: some View {
        #if os(macOS)
        Group {
            if let image = CburnettPieces.image(for: piece) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            } else {
                Text(piece.unicodeSymbol).font(.system(size: 42))
            }
        }
        .draggable(Self.encode(piece))
        #elseif os(iOS)
        Group {
            if let image = CburnettPieces.image(for: piece) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            } else {
                Text(piece.unicodeSymbol).font(.system(size: 42))
            }
        }
        .draggable(Self.encode(piece))
        #endif
    }

    public static func encode(_ piece: Piece) -> String {
        "chessground:\(piece.color.rawValue):\(piece.role.rawValue)"
    }

    public static func decode(_ text: String) -> Piece? {
        let parts = text.split(separator: ":")
        guard parts.count == 3, parts[0] == "chessground",
              let color = ChessColor(rawValue: String(parts[1])),
              let role = PieceRole(rawValue: String(parts[2])) else { return nil }
        return Piece(role: role, color: color)
    }
}

#if os(macOS)
import AppKit

private struct RightDrawingOverlay: NSViewRepresentable {
    let ground: Chessground

    func makeNSView(context: Context) -> DrawingEventView {
        let view = DrawingEventView()
        view.ground = ground
        return view
    }

    func updateNSView(_ view: DrawingEventView, context: Context) {
        view.ground = ground
    }
}

private final class DrawingEventView: NSView {
    weak var ground: Chessground?
    private var origin: Square?
    private var brush = "green"
    private var canSnap = true

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let type = NSApp.currentEvent?.type,
              type == .rightMouseDown || type == .rightMouseDragged || type == .rightMouseUp else { return nil }
        return super.hitTest(point)
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let ground else { return }
        ground.cancelMove()
        origin = ground.square(at: boardPoint(event), in: CGRect(origin: .zero, size: bounds.size))
        canSnap = ground.defaultSnapToValidMove
        let shift = event.modifierFlags.contains(.shift) || event.modifierFlags.contains(.control)
        let alternate = event.modifierFlags.contains(.option) || event.modifierFlags.contains(.command)
        brush = alternate ? (shift ? "yellow" : "blue") : (shift ? "red" : "green")
        if let origin { ground.setDrawingPreview(.init(origin: origin, brush: brush)) }
    }

    override func rightMouseDragged(with event: NSEvent) {
        guard let ground, let origin else { return }
        let rect = CGRect(origin: .zero, size: bounds.size)
        let point = boardPoint(event)
        if !rect.contains(point) { canSnap = false }
        guard let destination = canSnap
            ? ground.snappedSquare(from: origin, at: point, in: rect)
            : ground.square(at: point, in: rect) else { return }
        ground.setDrawingPreview(.init(origin: origin,
                                       destination: origin == destination ? nil : destination,
                                       brush: brush))
    }

    override func rightMouseUp(with event: NSEvent) {
        guard let ground, let origin else { return }
        defer { self.origin = nil; ground.setDrawingPreview(nil) }
        let rect = CGRect(origin: .zero, size: bounds.size)
        let point = boardPoint(event)
        let destination = canSnap
            ? ground.snappedSquare(from: origin, at: point, in: rect)
            : ground.square(at: point, in: rect)
        guard let destination else { return }
        ground.toggleShape(origin: origin, destination: origin == destination ? nil : destination, brush: brush)
    }

    private func boardPoint(_ event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x, y: bounds.height - point.y)
    }
}
#endif

private extension Color {
    init(hex: String) {
        var digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if digits.count == 3 {
            digits = digits.map { "\($0)\($0)" }.joined()
        }
        let value = UInt64(digits, radix: 16) ?? (hex.lowercased() == "white" ? 0xFFFFFF : 0x15781B)
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}
