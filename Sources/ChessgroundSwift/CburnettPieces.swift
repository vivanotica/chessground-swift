import Foundation

#if os(macOS)
import AppKit

@MainActor
enum CburnettPieces {
    private static let images: [String: NSImage] = {
        var result: [String: NSImage] = [:]
        for color in ChessColor.allCases {
            for role in PieceRole.allCases {
                let name = "cburnett-\(color.rawValue)-\(role.rawValue)"
                if let url = Bundle.module.url(forResource: name, withExtension: "svg"),
                   let image = NSImage(contentsOf: url) {
                    result[name] = image
                }
            }
        }
        return result
    }()

    static func image(for piece: Piece) -> NSImage? {
        images["cburnett-\(piece.color.rawValue)-\(piece.role.rawValue)"]
    }
}
#elseif os(iOS)
import UIKit

@MainActor
enum CburnettPieces {
    private static let images: [String: UIImage] = {
        var result: [String: UIImage] = [:]
        for color in ChessColor.allCases {
            for role in PieceRole.allCases {
                let name = "cburnett-\(color.rawValue)-\(role.rawValue)"
                if let url = Bundle.module.url(forResource: name, withExtension: "png"),
                   let image = UIImage(contentsOfFile: url.path) {
                    result[name] = image
                }
            }
        }
        return result
    }()

    static func image(for piece: Piece) -> UIImage? {
        images["cburnett-\(piece.color.rawValue)-\(piece.role.rawValue)"]
    }
}
#endif
