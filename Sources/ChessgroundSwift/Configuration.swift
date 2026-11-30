import Foundation

public struct ChessgroundConfig {
    public var fen: String?
    public var orientation: ChessColor?
    public var turnColor: ChessColor?
    public var check: ChessColor?
    public var clearCheck = false
    public var lastMove: [Square]?
    public var selected: Square?
    public var coordinates: Bool?
    public var coordinatesOnSquares: Bool?
    public var ranksPosition: RanksPosition?
    public var autoCastle: Bool?
    public var viewOnly: Bool?
    public var highlightLastMove: Bool?
    public var highlightCheck: Bool?
    public var customHighlights: [Square: String]?
    public var animationEnabled: Bool?
    public var animationDuration: TimeInterval?
    public var movable: MovableConfig?
    public var premovable: PremoveConfig?
    public var predroppable: PredropConfig?
    public var draggable: DragConfig?
    public var selectable: Bool?
    public var drawable: DrawableConfig?
    public var events: ChessgroundEvents?

    public init(fen: String? = nil, orientation: ChessColor? = nil, turnColor: ChessColor? = nil,
                viewOnly: Bool? = nil) {
        self.fen = fen
        self.orientation = orientation
        self.turnColor = turnColor
        self.viewOnly = viewOnly
    }
}

public struct MovableConfig {
    public var free: Bool?
    public var color: MovableColor?
    public var destinations: [Square: Set<Square>]?
    public var showDestinations: Bool?
    public var rookCastle: Bool?
    public var after: ((Square, Square, MoveMetadata) -> Void)?
    public var afterNewPiece: ((PieceRole, Square, MoveMetadata) -> Void)?
    public init(free: Bool? = nil, color: MovableColor? = nil,
                destinations: [Square: Set<Square>]? = nil) {
        self.free = free
        self.color = color
        self.destinations = destinations
    }
}

public struct PremoveConfig {
    public var enabled: Bool?
    public var showDestinations: Bool?
    public var castle: Bool?
    public var customDestinations: [Square: Set<Square>]?
    public var additionalRequirements: ((Square, Square, Piece, [Square: Piece]) -> Bool)?
    public var onSet: ((Move) -> Void)?
    public var onUnset: (() -> Void)?
    public init(enabled: Bool? = nil) { self.enabled = enabled }
}

public struct PredropConfig {
    public var enabled: Bool?
    public var onSet: ((Drop) -> Void)?
    public var onUnset: (() -> Void)?
    public init(enabled: Bool? = nil) { self.enabled = enabled }
}

public struct DragConfig {
    public var enabled: Bool?
    public var distance: Double?
    public var autoDistance: Bool?
    public var showGhost: Bool?
    public var deleteOnDropOff: Bool?
    public init(enabled: Bool? = nil) { self.enabled = enabled }
}

public struct DrawableConfig {
    public var enabled: Bool?
    public var visible: Bool?
    public var defaultSnapToValidMove: Bool?
    public var eraseOnMovablePieceClick: Bool?
    public var shapes: [DrawShape]?
    public var autoShapes: [DrawShape]?
    public var brushes: [String: DrawBrush]?
    public var onChange: (([DrawShape]) -> Void)?
    public init(enabled: Bool? = nil, visible: Bool? = nil) {
        self.enabled = enabled
        self.visible = visible
    }
}

public struct ChessgroundEvents {
    public var change: (() -> Void)?
    public var move: ((Square, Square, Piece?) -> Void)?
    public var dropNewPiece: ((Piece, Square) -> Void)?
    public var select: ((Square) -> Void)?
    public init(change: (() -> Void)? = nil,
                move: ((Square, Square, Piece?) -> Void)? = nil,
                dropNewPiece: ((Piece, Square) -> Void)? = nil,
                select: ((Square) -> Void)? = nil) {
        self.change = change
        self.move = move
        self.dropNewPiece = dropNewPiece
        self.select = select
    }
}
