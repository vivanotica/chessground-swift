import Foundation

public enum ChessColor: String, CaseIterable, Codable, Sendable {
    case white, black
    public var opposite: Self { self == .white ? .black : .white }
}

public enum PieceRole: String, CaseIterable, Codable, Sendable {
    case pawn, knight, bishop, rook, queen, king

    public init?(fenLetter: Character) {
        switch fenLetter.lowercased() {
        case "p": self = .pawn
        case "n": self = .knight
        case "b": self = .bishop
        case "r": self = .rook
        case "q": self = .queen
        case "k": self = .king
        default: return nil
        }
    }

    public var fenLetter: Character {
        switch self {
        case .pawn: "p"
        case .knight: "n"
        case .bishop: "b"
        case .rook: "r"
        case .queen: "q"
        case .king: "k"
        }
    }
}

public struct Piece: Equatable, Codable, Sendable {
    public var role: PieceRole
    public var color: ChessColor
    public var promoted: Bool

    public init(role: PieceRole, color: ChessColor, promoted: Bool = false) {
        self.role = role
        self.color = color
        self.promoted = promoted
    }

    public var unicodeSymbol: String {
        switch (color, role) {
        case (.white, .king): "♔"
        case (.white, .queen): "♕"
        case (.white, .rook): "♖"
        case (.white, .bishop): "♗"
        case (.white, .knight): "♘"
        case (.white, .pawn): "♙"
        case (.black, .king): "♚"
        case (.black, .queen): "♛"
        case (.black, .rook): "♜"
        case (.black, .bishop): "♝"
        case (.black, .knight): "♞"
        case (.black, .pawn): "♟"
        }
    }
}

public struct Square: Hashable, Codable, Sendable, CustomStringConvertible, ExpressibleByStringLiteral {
    public let file: Int
    public let rank: Int

    public init?(file: Int, rank: Int) {
        guard (0..<8).contains(file), (0..<8).contains(rank) else { return nil }
        self.file = file
        self.rank = rank
    }

    public init?(_ value: String) {
        let chars = Array(value.utf8)
        guard chars.count == 2,
              (97...104).contains(chars[0]),
              (49...56).contains(chars[1]) else { return nil }
        self.file = Int(chars[0] - 97)
        self.rank = Int(chars[1] - 49)
    }

    public init(stringLiteral value: String) {
        precondition(Square(value) != nil, "Invalid square: \(value)")
        self = Square(value)!
    }

    public var description: String {
        String(UnicodeScalar(file + 97)!) + String(rank + 1)
    }

    public static let all: [Square] = (0..<8).flatMap { rank in
        (0..<8).compactMap { file in Square(file: file, rank: rank) }
    }
}

public struct Move: Equatable, Sendable {
    public var origin: Square
    public var destination: Square
    public init(_ origin: Square, _ destination: Square) {
        self.origin = origin
        self.destination = destination
    }
}

public struct Drop: Equatable, Sendable {
    public var role: PieceRole
    public var square: Square
    public init(role: PieceRole, square: Square) {
        self.role = role
        self.square = square
    }
}

public struct MoveMetadata: Equatable, Sendable {
    public var premove: Bool
    public var predrop: Bool
    public var captured: Piece?
    public var controlKey: Bool
    public var holdTime: TimeInterval?
    public init(premove: Bool = false, predrop: Bool = false, captured: Piece? = nil,
                controlKey: Bool = false, holdTime: TimeInterval? = nil) {
        self.premove = premove
        self.predrop = predrop
        self.captured = captured
        self.controlKey = controlKey
        self.holdTime = holdTime
    }
}

public enum MovableColor: Equatable, Sendable {
    case white, black, both, none
    public init(_ color: ChessColor) { self = color == .white ? .white : .black }
    public func contains(_ color: ChessColor, turn: ChessColor) -> Bool {
        switch self {
        case .both: true
        case .none: false
        case .white: color == .white && turn == .white
        case .black: color == .black && turn == .black
        }
    }
    public var singleColor: ChessColor? {
        switch self {
        case .white: .white
        case .black: .black
        default: nil
        }
    }
}

public enum RanksPosition: Sendable { case left, right }

public struct DrawSVG: Equatable, Sendable {
    public enum Center: Sendable { case origin, destination, label }
    public var html: String
    public var center: Center
    public init(html: String, center: Center = .origin) {
        self.html = html
        self.center = center
    }
}

public struct DrawShape: Equatable, Sendable {
    public var origin: Square
    public var destination: Square?
    public var brush: String?
    public var lineWidth: Double?
    public var highlightColor: String?
    public var label: String?
    public var labelColor: String?
    public var below: Bool
    public var piece: Piece?
    public var customID: String?
    public var customSVG: DrawSVG?
    public var pieceScale: Double
    public var glyph: String?
    public var glyphStack: Int

    public init(origin: Square, destination: Square? = nil, brush: String? = "green",
                lineWidth: Double? = nil, highlightColor: String? = nil,
                label: String? = nil, labelColor: String? = nil, below: Bool = false,
                piece: Piece? = nil, customID: String? = nil,
                customSVG: DrawSVG? = nil, pieceScale: Double = 1,
                glyph: String? = nil, glyphStack: Int = 0) {
        self.origin = origin
        self.destination = destination
        self.brush = brush
        self.lineWidth = lineWidth
        self.highlightColor = highlightColor
        self.label = label
        self.labelColor = labelColor
        self.below = below
        self.piece = piece
        self.customID = customID
        self.customSVG = customSVG
        self.pieceScale = pieceScale
        self.glyph = glyph
        self.glyphStack = glyphStack
    }
}

public struct DrawBrush: Equatable, Sendable {
    public var color: String
    public var opacity: Double
    public var lineWidth: Double
    public init(color: String, opacity: Double = 1, lineWidth: Double = 10) {
        self.color = color
        self.opacity = opacity
        self.lineWidth = lineWidth
    }
}

public enum FEN {
    public static let initial = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"

    public static func read(_ fen: String) -> [Square: Piece] {
        let source = fen == "start" ? initial : fen
        var pieces: [Square: Piece] = [:]
        var file = 0
        var rank = 7
        var lastSquare: Square?
        for character in source {
            if character == " " || character == "[" { break }
            if character == "/" { rank -= 1; file = 0; lastSquare = nil; continue }
            if character == "~" {
                if let lastSquare { pieces[lastSquare]?.promoted = true }
                continue
            }
            if let count = character.wholeNumberValue {
                file += count
                lastSquare = nil
                continue
            }
            if let role = PieceRole(fenLetter: character), let square = Square(file: file, rank: rank) {
                pieces[square] = Piece(role: role, color: character.isUppercase ? .white : .black)
                lastSquare = square
            }
            file += 1
        }
        return pieces
    }

    public static func write(_ pieces: [Square: Piece]) -> String {
        (0..<8).reversed().map { rank in
            var row = ""
            var empty = 0
            for file in 0..<8 {
                let square = Square(file: file, rank: rank)!
                guard let piece = pieces[square] else { empty += 1; continue }
                if empty > 0 { row += String(empty); empty = 0 }
                let letter = String(piece.role.fenLetter)
                row += piece.color == .white ? letter.uppercased() : letter
                if piece.promoted { row += "~" }
            }
            if empty > 0 { row += String(empty) }
            return row
        }.joined(separator: "/")
    }
}
