import Foundation
import Combine
import CoreGraphics

@MainActor
public final class Chessground: ObservableObject {
    @Published public private(set) var pieces: [Square: Piece] = FEN.read(FEN.initial)
    @Published public private(set) var pieceIDs: [Square: UUID] = Dictionary(
        uniqueKeysWithValues: FEN.read(FEN.initial).keys.map { ($0, UUID()) }
    )
    @Published public private(set) var orientation: ChessColor = .white
    @Published public private(set) var turnColor: ChessColor = .white
    @Published public private(set) var check: Square?
    @Published public private(set) var lastMove: [Square]?
    @Published public private(set) var selected: Square?
    @Published public private(set) var currentPremove: Move?
    @Published public private(set) var currentPredrop: Drop?
    @Published public private(set) var shapes: [DrawShape] = []
    @Published public private(set) var autoShapes: [DrawShape] = []
    @Published public private(set) var drawingPreviewPoint: CGPoint?
    @Published public private(set) var drawingPreview: DrawShape?
    @Published public private(set) var exploding: Set<Square> = []
    @Published public private(set) var dropModePiece: Piece?
    @Published public private(set) var destroyed = false

    public private(set) var coordinates = true
    public private(set) var coordinatesOnSquares = false
    public private(set) var ranksPosition: RanksPosition = .right
    public private(set) var autoCastle = true
    public private(set) var viewOnly = false
    public private(set) var highlightLastMove = true
    public private(set) var highlightCheck = true
    public private(set) var customHighlights: [Square: String] = [:]
    public private(set) var animationEnabled = true
    public private(set) var animationDuration: TimeInterval = 0.2
    public private(set) var movableFree = true
    public private(set) var movableColor: MovableColor = .both
    public private(set) var destinations: [Square: Set<Square>]?
    public private(set) var showDestinations = true
    public private(set) var rookCastle = true
    public private(set) var premoveEnabled = true
    public private(set) var showPremoveDestinations = true
    public private(set) var premoveCastle = true
    public private(set) var customPremoveDestinations: [Square: Set<Square>]?
    public private(set) var predropEnabled = false
    public private(set) var draggableEnabled = true
    public private(set) var dragDistance = 3.0
    public private(set) var dragAutoDistance = true
    public private(set) var showDragGhost = true
    public private(set) var deleteOnDropOff = false
    public private(set) var selectable = true
    public private(set) var drawingEnabled = true
    public private(set) var drawingVisible = true
    public private(set) var defaultSnapToValidMove = true
    public private(set) var eraseOnMovablePieceClick = true
    public private(set) var brushes: [String: DrawBrush] = [
        "green": .init(color: "#15781B"),
        "red": .init(color: "#882020"),
        "blue": .init(color: "#003088"),
        "yellow": .init(color: "#e68f00"),
        "paleBlue": .init(color: "#003088", opacity: 0.4, lineWidth: 15),
        "paleGreen": .init(color: "#15781B", opacity: 0.4, lineWidth: 15),
        "paleRed": .init(color: "#882020", opacity: 0.4, lineWidth: 15),
        "paleGrey": .init(color: "#4a4a4a", opacity: 0.35, lineWidth: 15),
        "purple": .init(color: "#68217a", opacity: 0.65),
        "pink": .init(color: "#ee2080", opacity: 0.5),
        "white": .init(color: "#ffffff"),
        "paleWhite": .init(color: "#ffffff", opacity: 0.6),
        "variation": .init(color: "#ffffff", opacity: 0.5, lineWidth: 12),
    ]
    public var events = ChessgroundEvents()
    public var afterMove: ((Square, Square, MoveMetadata) -> Void)?
    public var afterNewPiece: ((PieceRole, Square, MoveMetadata) -> Void)?
    public var onPremoveSet: ((Move) -> Void)?
    public var onPremoveUnset: (() -> Void)?
    public var onPredropSet: ((Drop) -> Void)?
    public var onPredropUnset: (() -> Void)?
    public var onShapesChange: (([DrawShape]) -> Void)?
    public var additionalPremoveRequirements: ((Square, Square, Piece, [Square: Piece]) -> Bool)?

    private var holdStarted: Date?

    public convenience init() { self.init(ChessgroundConfig()) }
    public init(_ config: ChessgroundConfig) { set(config) }

    public func set(_ config: ChessgroundConfig) {
        if let fen = config.fen {
            let nextPieces = FEN.read(fen)
            pieceIDs = reconciledIDs(for: nextPieces)
            pieces = nextPieces
            shapes = config.drawable?.shapes ?? []
        }
        if let orientation = config.orientation { self.orientation = orientation; selected = nil }
        if let turnColor = config.turnColor { self.turnColor = turnColor }
        if config.clearCheck { check = nil }
        else if let color = config.check { check = pieces.first { $0.value.role == .king && $0.value.color == color }?.key }
        if let lastMove = config.lastMove { self.lastMove = lastMove.isEmpty ? nil : lastMove }
        if let selected = config.selected { self.selected = selected }
        if let value = config.coordinates { coordinates = value }
        if let value = config.coordinatesOnSquares { coordinatesOnSquares = value }
        if let value = config.ranksPosition { ranksPosition = value }
        if let value = config.autoCastle { autoCastle = value }
        if let value = config.viewOnly { viewOnly = value }
        if let value = config.highlightLastMove { highlightLastMove = value }
        if let value = config.highlightCheck { highlightCheck = value }
        if let value = config.customHighlights { customHighlights = value }
        if let value = config.animationEnabled { animationEnabled = value }
        if let value = config.animationDuration { animationDuration = value; if value < 0.07 { animationEnabled = false } }
        if let movable = config.movable {
            if let value = movable.free { movableFree = value }
            if let value = movable.color { movableColor = value }
            if let value = movable.destinations { destinations = value }
            if let value = movable.showDestinations { showDestinations = value }
            if let value = movable.rookCastle { rookCastle = value }
            if let value = movable.after { afterMove = value }
            if let value = movable.afterNewPiece { afterNewPiece = value }
        }
        if let premovable = config.premovable {
            if let value = premovable.enabled { premoveEnabled = value }
            if let value = premovable.showDestinations { showPremoveDestinations = value }
            if let value = premovable.castle { premoveCastle = value }
            if let value = premovable.customDestinations { customPremoveDestinations = value }
            if let value = premovable.additionalRequirements { additionalPremoveRequirements = value }
            if let value = premovable.onSet { onPremoveSet = value }
            if let value = premovable.onUnset { onPremoveUnset = value }
        }
        if let predroppable = config.predroppable {
            if let value = predroppable.enabled { predropEnabled = value }
            if let value = predroppable.onSet { onPredropSet = value }
            if let value = predroppable.onUnset { onPredropUnset = value }
        }
        if let draggable = config.draggable {
            if let value = draggable.enabled { draggableEnabled = value }
            if let value = draggable.distance { dragDistance = value }
            if let value = draggable.autoDistance { dragAutoDistance = value }
            if let value = draggable.showGhost { showDragGhost = value }
            if let value = draggable.deleteOnDropOff { deleteOnDropOff = value }
        }
        if let value = config.selectable { selectable = value }
        if let drawable = config.drawable {
            if let value = drawable.enabled { drawingEnabled = value }
            if let value = drawable.visible { drawingVisible = value }
            if let value = drawable.defaultSnapToValidMove { defaultSnapToValidMove = value }
            if let value = drawable.eraseOnMovablePieceClick { eraseOnMovablePieceClick = value }
            if let value = drawable.shapes { shapes = value }
            if let value = drawable.autoShapes { autoShapes = value }
            if let value = drawable.brushes { brushes = value }
            if let value = drawable.onChange { onShapesChange = value }
        }
        if let events = config.events {
            if let value = events.change { self.events.change = value }
            if let value = events.move { self.events.move = value }
            if let value = events.dropNewPiece { self.events.dropNewPiece = value }
            if let value = events.select { self.events.select = value }
        }
        if !rookCastle, movableColor == .white {
            let king: Square = "e1"
            destinations?[king]?.subtract(["a1", "h1"])
        }
        if !rookCastle, movableColor == .black {
            let king: Square = "e8"
            destinations?[king]?.subtract(["a8", "h8"])
        }
        objectWillChange.send()
    }

    public func getFen() -> String { FEN.write(pieces) }

    public func toggleOrientation() {
        orientation = orientation.opposite
        selected = nil
    }

    public func setPieces(_ changes: [Square: Piece?]) {
        var nextPieces = pieces
        for (square, piece) in changes { nextPieces[square] = piece }
        pieceIDs = reconciledIDs(for: nextPieces)
        pieces = nextPieces
    }

    private func reconciledIDs(for nextPieces: [Square: Piece]) -> [Square: UUID] {
        var result: [Square: UUID] = [:]
        var missing = pieces.filter { square, piece in
            guard let next = nextPieces[square] else { return true }
            return next.role != piece.role || next.color != piece.color
        }
        for (square, piece) in nextPieces where pieces[square]?.role == piece.role && pieces[square]?.color == piece.color {
            result[square] = pieceIDs[square] ?? UUID()
        }
        let additions = nextPieces.keys.filter { result[$0] == nil }
            .sorted { $0.description < $1.description }
        for square in additions {
            let piece = nextPieces[square]!
            let nearest = missing.keys.filter { missing[$0]?.role == piece.role && missing[$0]?.color == piece.color }
                .min { left, right in
                    let leftFile = left.file - square.file
                    let leftRank = left.rank - square.rank
                    let rightFile = right.file - square.file
                    let rightRank = right.rank - square.rank
                    let leftDistance = leftFile * leftFile + leftRank * leftRank
                    let rightDistance = rightFile * rightFile + rightRank * rightRank
                    return leftDistance < rightDistance
                }
            if let nearest {
                result[square] = pieceIDs[nearest] ?? UUID()
                missing[nearest] = nil
            } else {
                result[square] = UUID()
            }
        }
        return result
    }

    @discardableResult
    public func move(_ origin: Square, _ destination: Square) -> Bool {
        guard origin != destination, let piece = pieces[origin] else { return false }
        var captured = pieces[destination].flatMap { $0.color != piece.color ? $0 : nil }
        if piece.role == .pawn, origin.file != destination.file, pieces[destination] == nil,
           let captureSquare = Square(file: destination.file, rank: origin.rank),
           let enPassant = pieces[captureSquare], enPassant.role == .pawn,
           enPassant.color != piece.color {
            captured = enPassant
            pieces[captureSquare] = nil
            pieceIDs[captureSquare] = nil
        }
        events.move?(origin, destination, captured)
        if !tryCastle(origin, destination, piece: piece) {
            pieces[destination] = piece
            pieces[origin] = nil
            pieceIDs[destination] = pieceIDs.removeValue(forKey: origin) ?? UUID()
        }
        lastMove = [origin, destination]
        check = nil
        events.change?()
        return true
    }

    private func tryCastle(_ origin: Square, _ destination: Square, piece: Piece) -> Bool {
        guard autoCastle, piece.role == .king, (origin.rank == 0 || origin.rank == 7),
              origin.rank == destination.rank else { return false }
        var rookSquare = destination
        if origin.file == 4 && pieces[destination] == nil {
            if destination.file == 6 { rookSquare = Square(file: 7, rank: origin.rank)! }
            else if destination.file == 2 { rookSquare = Square(file: 0, rank: origin.rank)! }
        }
        guard let rook = pieces[rookSquare], rook.role == .rook, rook.color == piece.color else { return false }
        pieces[origin] = nil
        pieces[rookSquare] = nil
        let kingID = pieceIDs.removeValue(forKey: origin) ?? UUID()
        let rookID = pieceIDs.removeValue(forKey: rookSquare) ?? UUID()
        let kingFile = rookSquare.file > origin.file ? 6 : 2
        let rookFile = rookSquare.file > origin.file ? 5 : 3
        let kingDestination = Square(file: kingFile, rank: origin.rank)!
        let rookDestination = Square(file: rookFile, rank: origin.rank)!
        pieces[kingDestination] = piece
        pieces[rookDestination] = rook
        pieceIDs[kingDestination] = kingID
        pieceIDs[rookDestination] = rookID
        return true
    }

    @discardableResult
    public func newPiece(_ piece: Piece, at square: Square, force: Bool = false) -> Bool {
        guard pieces[square] == nil || force else { return false }
        events.dropNewPiece?(piece, square)
        pieces[square] = piece
        pieceIDs[square] = UUID()
        lastMove = [square]
        check = nil
        destinations = nil
        turnColor = turnColor.opposite
        events.change?()
        return true
    }

    public func selectSquare(_ square: Square?, force: Bool = false) {
        guard !viewOnly else { return }
        guard let square else { selected = nil; holdStarted = nil; return }
        if let dropModePiece {
            _ = dropExternalPiece(dropModePiece, at: square)
            self.dropModePiece = nil
            return
        }
        events.select?(square)
        if let selected, selected == square && !draggableEnabled {
            self.selected = nil
            holdStarted = nil
            return
        }
        if let selected, selected != square, selectable || force {
            if userMove(selected, square) { return }
        }
        if (selectable || draggableEnabled) && (isMovable(square) || isPremovable(square)) {
            selected = square
            holdStarted = Date()
        }
    }

    public func canMove(_ origin: Square, _ destination: Square) -> Bool {
        origin != destination && isMovable(origin) &&
            (movableFree || destinations?[origin]?.contains(destination) == true)
    }

    public func canDrag(_ square: Square) -> Bool {
        guard draggableEnabled, let piece = pieces[square] else { return false }
        if movableColor == .both { return true }
        return movableColor.singleColor == piece.color &&
            (turnColor == piece.color || premoveEnabled)
    }

    private func isMovable(_ square: Square) -> Bool {
        pieces[square].map { movableColor.contains($0.color, turn: turnColor) } ?? false
    }

    private func isPremovable(_ square: Square) -> Bool {
        guard let piece = pieces[square], let color = movableColor.singleColor else { return false }
        return premoveEnabled && color == piece.color && turnColor != piece.color
    }

    public func premoveDestinations(from square: Square) -> Set<Square> {
        guard isPremovable(square), let piece = pieces[square] else { return [] }
        let candidates = customPremoveDestinations?[square] ??
            Premove.destinations(from: square, piece: piece, pieces: pieces, castle: premoveCastle)
        return Set(candidates.filter { additionalPremoveRequirements?(square, $0, piece, pieces) ?? true })
    }

    @discardableResult
    public func userMove(_ origin: Square, _ destination: Square, controlKey: Bool = false) -> Bool {
        guard !viewOnly else { return false }
        if canMove(origin, destination) {
            let captured = captureForMove(origin, destination)
            guard move(origin, destination) else { return false }
            destinations = nil
            turnColor = turnColor.opposite
            selected = nil
            let held = holdStarted.map { Date().timeIntervalSince($0) }
            holdStarted = nil
            afterMove?(origin, destination, .init(captured: captured, controlKey: controlKey, holdTime: held))
            return true
        }
        if isPremovable(origin), premoveDestinations(from: origin).contains(destination) {
            cancelPredrop()
            let premove = Move(origin, destination)
            currentPremove = premove
            selected = nil
            onPremoveSet?(premove)
            return true
        }
        selected = nil
        return false
    }

    private func captureForMove(_ origin: Square, _ destination: Square) -> Piece? {
        guard let piece = pieces[origin] else { return nil }
        if let target = pieces[destination], target.color != piece.color { return target }
        if piece.role == .pawn && origin.file != destination.file && pieces[destination] == nil,
           let square = Square(file: destination.file, rank: origin.rank),
           let target = pieces[square], target.color != piece.color, target.role == .pawn { return target }
        return nil
    }

    @discardableResult
    public func playPremove() -> Bool {
        guard let premove = currentPremove else { return false }
        defer { cancelPremove() }
        guard canMove(premove.origin, premove.destination) else { return false }
        let captured = captureForMove(premove.origin, premove.destination)
        guard move(premove.origin, premove.destination) else { return false }
        destinations = nil
        turnColor = turnColor.opposite
        afterMove?(premove.origin, premove.destination, .init(premove: true, captured: captured))
        return true
    }

    public func cancelPremove() {
        guard currentPremove != nil else { return }
        currentPremove = nil
        onPremoveUnset?()
    }

    public func setPredrop(_ drop: Drop) {
        guard predropEnabled, let color = movableColor.singleColor,
              turnColor != color, drop.role != .pawn || (drop.square.rank != 0 && drop.square.rank != 7),
              pieces[drop.square]?.color != color else { return }
        cancelPremove()
        currentPredrop = drop
        onPredropSet?(drop)
    }

    public func beginDropMode(_ piece: Piece) { dropModePiece = piece }
    public func cancelDropMode() { dropModePiece = nil }

    @discardableResult
    public func dropExternalPiece(_ piece: Piece, at square: Square, force: Bool = false) -> Bool {
        guard !viewOnly else { return false }
        if force || movableColor.contains(piece.color, turn: turnColor) {
            let success = newPiece(piece, at: square, force: force)
            if success { afterNewPiece?(piece.role, square, .init()) }
            return success
        }
        if predropEnabled, movableColor.singleColor == piece.color,
           turnColor != piece.color,
           (piece.role != .pawn || (square.rank != 0 && square.rank != 7)),
           pieces[square]?.color != piece.color {
            setPredrop(.init(role: piece.role, square: square))
            return true
        }
        return false
    }

    @discardableResult
    public func playPredrop(validate: (Drop) -> Bool) -> Bool {
        guard let drop = currentPredrop else { return false }
        defer { cancelPredrop() }
        guard validate(drop), let color = movableColor.singleColor else { return false }
        let result = newPiece(.init(role: drop.role, color: color), at: drop.square)
        if result { afterNewPiece?(drop.role, drop.square, .init(predrop: true)) }
        return result
    }

    public func cancelPredrop() {
        guard currentPredrop != nil else { return }
        currentPredrop = nil
        onPredropUnset?()
    }

    public func cancelMove() {
        cancelPremove()
        cancelPredrop()
        selected = nil
    }

    public func stop() {
        movableColor = .none
        destinations = nil
        cancelMove()
    }

    public func redrawAll() { objectWillChange.send() }

    public func destroy() {
        stop()
        destroyed = true
        viewOnly = true
        dropModePiece = nil
        events = ChessgroundEvents()
        afterMove = nil
        afterNewPiece = nil
        onPremoveSet = nil
        onPremoveUnset = nil
        onPredropSet = nil
        onPredropUnset = nil
        onShapesChange = nil
    }

    public func explode(_ squares: [Square]) {
        exploding = Set(squares)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            exploding = []
        }
    }

    public func setShapes(_ value: [DrawShape]) { shapes = value }
    public func setAutoShapes(_ value: [DrawShape]) { autoShapes = value }

    public func setDrawingPreview(_ shape: DrawShape?, point: CGPoint? = nil) {
        drawingPreviewPoint = shape == nil ? nil : point
        drawingPreview = shape
    }

    public func snappedSquare(from origin: Square, at point: CGPoint, in bounds: CGRect) -> Square? {
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        return Square.all.filter { square in
            let dx = abs(square.file - origin.file)
            let dy = abs(square.rank - origin.rank)
            return square == origin || dx == dy || dx == 0 || dy == 0 ||
                (dx == 1 && dy == 2) || (dx == 2 && dy == 1)
        }.min { left, right in
            let a = center(of: left, in: bounds)
            let b = center(of: right, in: bounds)
            let da = pow(a.x - point.x, 2) + pow(a.y - point.y, 2)
            let db = pow(b.x - point.x, 2) + pow(b.y - point.y, 2)
            return da < db
        }
    }

    public func toggleShape(origin: Square, destination: Square?, brush: String = "green") {
        let index = shapes.firstIndex { $0.origin == origin && $0.destination == destination }
        if let index {
            let old = shapes.remove(at: index)
            if old.brush != brush { shapes.append(.init(origin: origin, destination: destination, brush: brush)) }
        } else {
            shapes.append(.init(origin: origin, destination: destination, brush: brush))
        }
        onShapesChange?(shapes)
    }

    public func clearShapes() {
        guard !shapes.isEmpty else { return }
        shapes = []
        onShapesChange?(shapes)
    }

    func clearShapesForBoardPress(at square: Square) {
        guard selected == nil, drawingEnabled else { return }
        let piece = pieces[square]
        if eraseOnMovablePieceClick || piece == nil || piece?.color != turnColor {
            clearShapes()
        }
    }

    public func square(at point: CGPoint, in bounds: CGRect) -> Square? {
        guard bounds.width > 0, bounds.height > 0, bounds.contains(point) else { return nil }
        var file = Int((point.x - bounds.minX) / bounds.width * 8)
        var rank = 7 - Int((point.y - bounds.minY) / bounds.height * 8)
        if orientation == .black { file = 7 - file; rank = 7 - rank }
        return Square(file: file, rank: rank)
    }

    public func center(of square: Square, in bounds: CGRect) -> CGPoint {
        let file = orientation == .white ? square.file : 7 - square.file
        let rank = orientation == .white ? 7 - square.rank : square.rank
        return CGPoint(x: bounds.minX + (CGFloat(file) + 0.5) * bounds.width / 8,
                       y: bounds.minY + (CGFloat(rank) + 0.5) * bounds.height / 8)
    }
}
