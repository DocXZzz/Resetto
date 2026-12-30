/// The speech box's first line types out once per opening of the panel and on every change.
/// `shownLine` is the line that has started typing since the panel opened.
public enum TypedLine {
    public static func types(
        _ title: String, isVisible: Bool, motionAllowed: Bool, shownLine: String?
    ) -> Bool {
        isVisible && motionAllowed && shownLine != title
    }

    /// How many letters to draw. `progress` belongs to the view on screen; a closed panel draws
    /// none, so the whole line never flashes on open.
    public static func letters(
        _ title: String, motionAllowed: Bool, progress: (title: String, letters: Int), shownLine: String?
    ) -> Int {
        if !motionAllowed { return title.count }
        if progress.title == title { return progress.letters }
        return shownLine == title ? title.count : 0
    }
}
