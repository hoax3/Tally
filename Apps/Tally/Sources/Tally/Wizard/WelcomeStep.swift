import SwiftUI

struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("Welcome to Tally.")
                .font(.title)
                .foregroundStyle(Palette.body)
            Text("Tally lives in your menubar and quietly asks what you worked on each hour. You'll pick from AI-generated suggestions in under five seconds.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.bodyDim)
                .padding(.horizontal, 40)
        }
        .padding(.top, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
