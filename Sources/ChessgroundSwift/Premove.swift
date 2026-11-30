import Foundation

public enum Premove {
    public static func destinations(from origin: Square, piece: Piece,
                                    pieces: [Square: Piece], castle: Bool = true) -> Set<Square> {
        let direction = piece.color == .white ? 1 : -1
        return Set(Square.all.filter { destination in
            guard destination != origin else { return false }
            let dx = destination.file - origin.file
            let dy = destination.rank - origin.rank
            let ax = abs(dx)
            let ay = abs(dy)
            switch piece.role {
            case .pawn:
                if ax == 1 && dy == direction { return true }
                return dx == 0 && (dy == direction ||
                    (dy == 2 * direction && origin.rank == (piece.color == .white ? 1 : 6)))
            case .knight: return (ax == 1 && ay == 2) || (ax == 2 && ay == 1)
            case .bishop: return ax == ay
            case .rook: return dx == 0 || dy == 0
            case .queen: return ax == ay || dx == 0 || dy == 0
            case .king:
                if ax <= 1 && ay <= 1 { return true }
                guard castle, dy == 0, origin.rank == (piece.color == .white ? 0 : 7) else { return false }
                guard let rook = pieces[destination], rook.role == .rook, rook.color == piece.color else {
                    if origin.file == 4, destination.file == 2 || destination.file == 6 {
                        let rookFile = destination.file == 2 ? 0 : 7
                        let rookSquare = Square(file: rookFile, rank: origin.rank)!
                        return pieces[rookSquare]?.role == .rook && pieces[rookSquare]?.color == piece.color
                    }
                    return false
                }
                return true
            }
        })
    }
}
