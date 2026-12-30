/// Makes a path wrap only as a whole: every character is joined to the next, and a break is
/// allowed in front, which a leading `/` would otherwise forbid. Neither mark has a width. For
/// display only.
public func unbroken(_ text: String) -> String {
    "\u{200B}" + text.map(String.init).joined(separator: "\u{2060}")
}
