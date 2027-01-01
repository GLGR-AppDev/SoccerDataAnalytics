import XCTest
@testable import SoccerDataKit

final class GameStatsImportTests: XCTestCase {
    func testCSV() throws {
        let csv = "Date,Opponent,Result,Minutes,Goalkeeping: Saves,Goals Against,Notes\r\n" +
                  "2026-01-10,\"Team A, Blue\",W 2-1,50,7,1,good game\n" +
                  "01/17/2026,Team B,L 0-2,40,4,2,\n"
        let g = try GameStatsImport.parseCSV(csv)
        XCTAssertEqual(g.count, 2)
        XCTAssertEqual(g[0].opponent, "Team A, Blue")
        XCTAssertEqual(g[0].minutes, 50)
        XCTAssertEqual(g[0].stats.first { $0.name == "Saves" }?.category, "Goalkeeping")
        XCTAssertEqual(g[0].stats.first { $0.name == "Saves" }?.value, 7)
        XCTAssertNil(g[0].stats.first { $0.name == "Notes" }, "text columns are not stats")
    }

    func testJSON() throws {
        let json = #"{"games":[{"date":"2026-01-10","opponent":"Team A","player":"Player A","saves":7,"distribution %":82}]}"#
        let g = try GameStatsImport.parse(data: Data(json.utf8), filename: "export.json")
        XCTAssertEqual(g.first?.player, "Player A")
        XCTAssertEqual(g.first?.stats.count, 2)
    }
}
