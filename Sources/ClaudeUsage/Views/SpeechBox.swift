import SwiftUI
import UsageCore

/// What the companion says under the scene: a first line, then the facts. The tail points up
/// at the character.
struct SpeechBox: View {
    let model: SpeechModel
    let theme: ThemeID
    /// The panel is on screen.
    let isVisible: Bool
    let motionAllowed: Bool
    /// Outlives this view, which a visit to Settings replaces.
    @Binding var shownLine: String?
    let retry: () -> Void

    @Environment(\.skin) private var skin

    /// `#` takes the box color.
    private static let tail = ["i......", "ii.....", "i#i....", "i##i...", "i###i..", "i####i."]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TypedTitle(
                title: model.title, isVisible: isVisible, motionAllowed: motionAllowed, shownLine: $shownLine)
                .foregroundStyle(Color(PixelColor.ink))
            ForEach(Array(model.facts.enumerated()), id: \.offset) {
                FactRow(fact: $0.element).padding(.top, 3)
            }
            if model.showsRetry {
                Button(action: retry) { PixelKeyTitle("Retry") }
                    .buttonStyle(PixelKeyStyle(surface: .box))
                    .padding(.top, 9)
            }
        }
        .padding(EdgeInsets(top: 9, leading: 12, bottom: 12, trailing: 12))
        .frame(width: 264, alignment: .leading)
        .background(alignment: .bottom) { Color(skin.boxEdge).frame(height: 3) }
        .pixelFrame(fill: skin.box, border: .ink)
        .overlay(alignment: .topLeading) {
            // The tip sits over the tail column; the box starts 18 pt into the panel.
            PixelIconView(rows: Self.tail, tint: skin.box, pixel: 3)
                .offset(x: CGFloat(3 * theme.tailColumn - 18), y: -15)
        }
        .accessibilityElement(children: .contain)
        // The scene already speaks the session value, and the theme lines are decoration.
        .accessibilityHidden(!model.isProblem)
    }
}

/// Types the line out when the panel opens and when the line changes. The whole line takes its
/// space from the start, so nothing moves, and only this view updates for each letter.
private struct TypedTitle: View {
    let title: String
    let isVisible: Bool
    let motionAllowed: Bool
    @Binding var shownLine: String?

    @State private var typed = (title: "", letters: 0)

    private struct Line: Equatable {
        var title: String
        var typing: Bool
    }

    var body: some View {
        Text(text)
            .pixelText(bold: true)
            .fixedSize(horizontal: false, vertical: true)
            .task(id: Line(title: title, typing: isVisible && motionAllowed)) {
                guard TypedLine.types(
                    title, isVisible: isVisible, motionAllowed: motionAllowed, shownLine: shownLine)
                else {
                    typed = ("", 0)
                    return
                }
                shownLine = title
                typed = (title, 0)
                for letters in stride(from: 1, through: title.count, by: 1) {
                    try? await Task.sleep(for: .milliseconds(28))
                    guard !Task.isCancelled else { return }
                    typed = (title, letters)
                }
            }
    }

    private var text: AttributedString {
        let letters = TypedLine.letters(
            title, motionAllowed: motionAllowed, progress: typed, shownLine: shownLine)
        var rest = AttributedString(String(title.dropFirst(letters)))
        rest.foregroundColor = .clear
        return AttributedString(String(title.prefix(letters))) + rest
    }
}

private struct FactRow: View {
    let fact: SpeechFact

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if let icon = fact.severity?.icon {
                PixelIconView(rows: icon.rows, tint: .ink).padding(.top, 1.5)
            }
            PixelMarkdown(fact.text, surface: .box, lead: lead)
        }
        .foregroundStyle(Color(PixelColor.brick))
    }

    private var lead: AttributedString {
        guard let word = fact.word else { return AttributedString() }
        var bold = AttributedString(word)
        bold.font = PixelType.bold
        bold.foregroundColor = Color(PixelColor.ink)
        return bold + AttributedString(" · ")
    }
}

@MainActor
private func boxPreview(
    _ state: AppState, theme: ThemeID, locale: String = "en_GB"
) -> some View {
    SpeechBox(
        model: presentSpeech(
            state, theme: theme, now: Date(), locale: Locale(identifier: locale), timeZone: .current),
        theme: theme, isVisible: false, motionAllowed: false, shownLine: .constant(nil), retry: {})
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
        .panelGround(theme)
        .environment(\.skin, theme.skin)
        .focusEffectDisabled()
}

@MainActor
private func failed(_ error: UsageFetchError, from state: AppState = previewState()) -> AppState {
    var state = state
    state.apply(error: error)
    return state
}

#Preview("Every row") {
    HStack(alignment: .top, spacing: 0) {
        VStack(spacing: 0) {
            boxPreview(failed(.signIn(.notSignedIn)), theme: .potion)
            boxPreview(AppState(isFetching: true), theme: .potion)
            boxPreview(previewState(session: 0), theme: .potion)
            boxPreview(previewState(session: 42), theme: .potion)
        }
        VStack(spacing: 0) {
            boxPreview(failed(.signIn(.cliNotFound)), theme: .moon)
            boxPreview(AppState(attempted: true), theme: .moon)
            boxPreview(previewState(session: 78), theme: .moon)
        }
        VStack(spacing: 0) {
            boxPreview(failed(.cliFailed(status: 124)), theme: .duck)
            boxPreview(previewState(session: 20, weekly: 100), theme: .duck)
            boxPreview(previewState(session: 93), theme: .duck)
        }
        VStack(spacing: 0) {
            boxPreview(failed(.formatChanged), theme: .sakura)
            boxPreview(previewState(session: 42, weekly: 94), theme: .sakura)
            boxPreview(previewState(session: 103), theme: .sakura)
        }
    }
}

#Preview("Thai and 12-hour dates") {
    VStack(spacing: 0) {
        boxPreview(previewState(session: 20, weekly: 100), theme: .potion, locale: "th_TH")
        boxPreview(previewState(session: 78), theme: .moon, locale: "th_TH")
        boxPreview(previewState(session: 20, weekly: 100), theme: .duck, locale: "en_US")
        boxPreview(previewState(session: 103), theme: .sakura, locale: "en_US")
    }
}

#Preview("Typing") {
    SpeechBox(
        model: presentSpeech(
            previewState(), theme: .potion, now: Date(), locale: .current, timeZone: .current),
        theme: .potion, isVisible: true, motionAllowed: true, shownLine: .constant(nil), retry: {})
        .padding(18)
        .panelGround(.potion)
}
