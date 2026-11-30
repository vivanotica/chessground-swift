import XCTest
import Foundation
@testable import ChessgroundSwift

@MainActor
final class ChessgroundTests: XCTestCase {
    func testUpstreamGlyphResourcesAreValidSVG() {
        XCTAssertEqual(ChessgroundGlyphs.svg.count, 44)
        for (symbol, fragment) in ChessgroundGlyphs.svg {
            let data = Data("<svg xmlns='http://www.w3.org/2000/svg'>\(fragment)</svg>".utf8)
            let parser = XMLParser(data: data)
            XCTAssertNotNil(NativeSVGRenderer.image(markup: fragment, size: CGSize(width: 100, height: 100)), "Native rendering failed for \(symbol)")
            XCTAssertTrue(parser.parse(), "Invalid SVG for \(symbol): \(String(describing: parser.parserError))")
        }
    }

    func testAnnotationConfigurationSurvivesBoardUpdates() {
        let ground = Chessground()
        let shape = DrawShape(origin: "e4", brush: nil,
                              piece: Piece(role: .knight, color: .white),
                              customSVG: DrawSVG(html: "<circle cx='50' cy='50' r='20'/>", center: .destination),
                              pieceScale: 0.7, glyph: "?!", glyphStack: 1)
        ground.setAutoShapes([shape])
        ground.toggleOrientation()
        XCTAssertEqual(ground.autoShapes, [shape])
        XCTAssertEqual(ground.autoShapes.first?.pieceScale, 0.7)
    }

    func testFENRoundTripWithPromotedPieceAndMetadata() {
        let fen = "8/2Q~5/8/8/8/8/8/4k3 w - - 0 1"
        let ground = Chessground(.init(fen: fen))
        XCTAssertEqual(ground.getFen(), "8/2Q~5/8/8/8/8/8/4k3")
        XCTAssertEqual(ground.pieces["c7"], Piece(role: .queen, color: .white, promoted: true))
        XCTAssertEqual(FEN.write(FEN.read("start")), FEN.initial)
    }

    func testDestinationRestrictionAndCallbackMetadata() {
        let ground = Chessground()
        var config = ChessgroundConfig()
        config.movable = MovableConfig(free: false, color: .white,
                                       destinations: ["e2": ["e3", "e4"]])
        var callback: MoveMetadata?
        config.movable?.after = { _, _, metadata in callback = metadata }
        ground.set(config)
        XCTAssertFalse(ground.userMove("e2", "e5"))
        XCTAssertTrue(ground.userMove("e2", "e4"))
        XCTAssertEqual(ground.pieces["e4"], Piece(role: .pawn, color: .white))
        XCTAssertNil(ground.destinations)
        XCTAssertEqual(ground.turnColor, .black)
        XCTAssertEqual(callback?.premove, false)
    }

    func testPremoveWaitsUntilTurnAndDestinationsArrive() {
        let ground = Chessground()
        var config = ChessgroundConfig(turnColor: .black)
        config.movable = MovableConfig(free: false, color: .white, destinations: [:])
        ground.set(config)
        XCTAssertTrue(ground.userMove("e2", "e4"))
        XCTAssertEqual(ground.currentPremove, Move("e2", "e4"))
        XCTAssertFalse(ground.playPremove())
        XCTAssertNil(ground.currentPremove)
        XCTAssertTrue(ground.userMove("e2", "e4"))
        config = ChessgroundConfig(turnColor: .white)
        config.movable = MovableConfig(destinations: ["e2": ["e4"]])
        ground.set(config)
        XCTAssertTrue(ground.playPremove())
        XCTAssertEqual(ground.pieces["e4"]?.role, .pawn)
    }

    func testChess960CastleAndEnPassantCapture() {
        let ground = Chessground(.init(fen: "4k3/8/8/3pP3/8/8/8/R3K2R"))
        XCTAssertTrue(ground.move("e5", "d6"))
        XCTAssertNil(ground.pieces["d5"])
        XCTAssertEqual(ground.pieces["d6"]?.role, .pawn)
        XCTAssertTrue(ground.move("e1", "h1"))
        XCTAssertEqual(ground.pieces["g1"]?.role, .king)
        XCTAssertEqual(ground.pieces["f1"]?.role, .rook)
    }

    func testOrientationMapping() {
        let ground = Chessground()
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 800)
        XCTAssertEqual(ground.square(at: CGPoint(x: 50, y: 750), in: bounds), "a1")
        ground.toggleOrientation()
        XCTAssertEqual(ground.square(at: CGPoint(x: 50, y: 750), in: bounds), "h8")
    }

    func testPremoveGeometryMatchesUpstreamBlockedPosition() {
        let ground = Chessground(.init(fen: "rnbqkbnr/ppppp1pp/5p2/8/8/8/PPPPPPPP/RNBQKBNR",
                                       turnColor: .white))
        var config = ChessgroundConfig()
        config.movable = MovableConfig(color: .black)
        ground.set(config)
        XCTAssertEqual(ground.premoveDestinations(from: "a7"), ["a6", "a5", "b6"])
        XCTAssertEqual(ground.premoveDestinations(from: "b8"), ["a6", "c6", "d7"])
        XCTAssertEqual(ground.premoveDestinations(from: "e8"),
                       ["d8", "f8", "d7", "e7", "f7", "g8", "h8", "c8", "a8"])
        XCTAssertTrue(ground.premoveDestinations(from: "e2").isEmpty)
    }

    func testExternalPieceDropCanQueueAndPlayPredrop() {
        let ground = Chessground(.init(fen: "4k3/8/8/8/8/8/8/4K3", turnColor: .black))
        var config = ChessgroundConfig()
        config.movable = MovableConfig(color: .white)
        config.predroppable = PredropConfig(enabled: true)
        ground.set(config)
        ground.beginDropMode(.init(role: .knight, color: .white))
        ground.selectSquare("f3")
        XCTAssertEqual(ground.currentPredrop, Drop(role: .knight, square: "f3"))
        XCTAssertNil(ground.pieces["f3"])
        XCTAssertFalse(ground.playPredrop { _ in false })
        XCTAssertNil(ground.currentPredrop)
        XCTAssertTrue(ground.dropExternalPiece(.init(role: .knight, color: .white), at: "f3"))
        XCTAssertTrue(ground.playPredrop { $0.square == "f3" })
        XCTAssertEqual(ground.pieces["f3"], Piece(role: .knight, color: .white))
    }

    func testDrawingToggleAndGeometricSnap() {
        let ground = Chessground()
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 800)
        let target = ground.center(of: "f6", in: bounds)
        XCTAssertEqual(ground.snappedSquare(from: "e4", at: target, in: bounds), "f6")
        ground.toggleShape(origin: "e4", destination: "f6", brush: "green")
        XCTAssertEqual(ground.shapes.count, 1)
        ground.toggleShape(origin: "e4", destination: "f6", brush: "green")
        XCTAssertTrue(ground.shapes.isEmpty)
    }

    func testPieceIdentityFollowsMovesAndCaptures() {
        let ground = Chessground(.init(fen: "4k3/8/8/3p4/4P3/8/8/4K3"))
        let pawnID = ground.pieceIDs["e4"]
        let capturedID = ground.pieceIDs["d5"]
        XCTAssertTrue(ground.move("e4", "d5"))
        XCTAssertEqual(ground.pieceIDs["d5"], pawnID)
        XCTAssertNotEqual(ground.pieceIDs["d5"], capturedID)
        XCTAssertNil(ground.pieceIDs["e4"])
    }

    func testRemoteFENUpdateMatchesMovingPieceForAnimation() {
        let ground = Chessground(.init(fen: "4k3/8/8/8/8/8/4P3/4K3"))
        let pawnID = ground.pieceIDs["e2"]
        ground.set(.init(fen: "4k3/8/8/8/4P3/8/8/4K3"))
        XCTAssertEqual(ground.pieceIDs["e4"], pawnID)
        XCTAssertNil(ground.pieceIDs["e2"])
    }

    func testDrawingErasureRespectsMovablePiecePreference() {
        let ground = Chessground()
        var config = ChessgroundConfig()
        var drawable = DrawableConfig()
        drawable.eraseOnMovablePieceClick = false
        config.drawable = drawable
        ground.set(config)
        ground.setShapes([.init(origin: "e4", destination: "e5")])
        ground.clearShapesForBoardPress(at: "e2")
        XCTAssertEqual(ground.shapes.count, 1)
        ground.clearShapesForBoardPress(at: "e4")
        XCTAssertTrue(ground.shapes.isEmpty)
    }

    #if os(macOS)
    func testOriginalCburnettPieceImagesAreAvailable() {
        for color in ChessColor.allCases {
            for role in PieceRole.allCases {
                let piece = Piece(role: role, color: color)
                let image = CburnettPieces.image(for: piece)
                XCTAssertNotNil(image, "Missing SVG for \(color.rawValue) \(role.rawValue)")
                XCTAssertEqual(image?.size.width, 45)
                XCTAssertEqual(image?.size.height, 45)
            }
        }
    }
    #elseif os(iOS)
    func testOriginalCburnettPieceImagesAreAvailable() {
        for color in ChessColor.allCases {
            for role in PieceRole.allCases {
                let piece = Piece(role: role, color: color)
                let image = CburnettPieces.image(for: piece)
                XCTAssertNotNil(image, "Missing PNG for \(color.rawValue) \(role.rawValue)")
                XCTAssertEqual(image?.size.width, 180)
                XCTAssertEqual(image?.size.height, 180)
            }
        }
    }
    #endif
}
