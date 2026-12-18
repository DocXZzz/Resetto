import SwiftUI
import UsageCore

struct SignedOutView: View {
    let problem: SignInProblem
    let retry: () -> Void

    var body: some View {
        let model = presentSignedOut(problem)
        VStack(spacing: 8) {
            Image(systemName: model.symbol)
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(model.title).font(.headline)
            Text(.init(model.message))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = model.detail {
                Text(.init(detail))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Retry", action: retry).controlSize(.regular)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .contain)
    }
}

#Preview("Signed out") {
    VStack {
        SignedOutView(problem: .notSignedIn, retry: {})
        SignedOutView(problem: .cliNotFound, retry: {})
    }
    .padding().frame(width: 300)
}
