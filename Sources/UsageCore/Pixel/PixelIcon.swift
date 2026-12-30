/// An 11×11 panel icon. `#` takes the tint, other keys are palette colors.
public enum PixelIcon: CaseIterable, Sendable {
    case refresh, gear, power, back, check, copy, warning, critical, limit

    public var rows: [String] {
        switch self {
        case .refresh:
            [
                "...#####.#.", "..##...###.", ".##....###.", ".#....####.", "#..........", "#.........#",
                "..........#", ".####....#.", ".###....##.", ".###...##..", ".#.#####...",
            ]
        case .gear:
            [
                "....###....", ".##.###.##.", ".#########.", "..##...##..", "###.....###", "###.....###",
                "###.....###", "..##...##..", ".#########.", ".##.###.##.", "....###....",
            ]
        case .power:
            [
                ".....#.....", ".....#.....", "..##.#.##..", ".##..#..##.", ".#...#...#.", "##.......##",
                "##.......##", ".#.......#.", ".##.....##.", "..#######..", "....###....",
            ]
        case .back:
            [
                "...........", "....#......", "...##......", "..###......", ".#########.", ".#########.",
                "..###......", "...##......", "....#......", "...........", "...........",
            ]
        case .check:
            [
                "...........", ".........##", "........###", ".......###.", "##....###..", "###..###...",
                ".######....", "..####.....", "...##......", "...........", "...........",
            ]
        case .copy:
            [
                "#######....", "#.....#....", "#.....#....", "#...#######", "#...#.....#", "#...#.....#",
                "#...#.....#", "#####.....#", "....#.....#", "....#.....#", "....#######",
            ]
        case .warning:
            [
                ".....i.....", "....ioi....", "...ioooi...", "...ioioi...", "..iooiooi..", "..iooiooi..",
                ".ioooooooi.", ".ioooioooi.", "iiiiiiiiiii", "...........", "...........",
            ]
        case .critical:
            [
                "...iiiii...", "..irrrrri..", ".irrrwrrri.", ".irrrwrrri.", ".irrrwrrri.", ".irrrrrrri.",
                ".irrrwrrri.", "..irrrrri..", "...iiiii...", "...........", "...........",
            ]
        case .limit:
            [
                ".iiiiiiiii.", "..iwwwwwi..", "...iwywi...", "....iyi....", "....iyi....", "...iwywi...",
                "..iwyyywi..", "..iyyyyyi..", ".iiiiiiiii.", "...........", "...........",
            ]
        }
    }

    /// Eight dots on a ring, three lit ones moving one place clockwise per step.
    public static func busyRows(step: Int) -> [String] {
        let dots = [(4, 0), (7, 1), (8, 4), (7, 7), (4, 8), (1, 7), (0, 4), (1, 1)]
        var grid = [[Character]](repeating: [Character](repeating: ".", count: 11), count: 11)
        for (index, (x, y)) in dots.enumerated() {
            let lit = floorMod(index - step % dots.count, dots.count) < 3
            let key: Character = lit ? "#" : PixelColor.floorEdge.rawValue
            for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                grid[y + dy][x + dx] = key
            }
        }
        return grid.map { String($0) }
    }
}

extension UsageSeverity {
    public var icon: PixelIcon? {
        switch self {
        case .normal: nil
        case .warning: .warning
        case .critical: .critical
        case .limit: .limit
        }
    }
}
