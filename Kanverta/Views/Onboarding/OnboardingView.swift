import SwiftUI

struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "arrow.triangle.2.circlepath",
            title: String(localized: "onboarding.welcome.title"),
            description: String(localized: "onboarding.welcome.description"),
            accentColor: .kanvertaAccent
        ),
        OnboardingPage(
            icon: "camera.viewfinder",
            title: String(localized: "onboarding.scan.title"),
            description: String(localized: "onboarding.scan.description"),
            accentColor: .kanvertaAmber
        ),
        OnboardingPage(
            icon: "chart.line.uptrend.xyaxis",
            title: String(localized: "onboarding.rates.title"),
            description: String(localized: "onboarding.rates.description"),
            accentColor: .kanvertaSuccess
        ),
        OnboardingPage(
            icon: "rectangle.3.group",
            title: String(localized: "onboarding.widgets.title"),
            description: String(localized: "onboarding.widgets.description"),
            accentColor: .kanvertaAccent
        ),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if currentPage < pages.count - 1 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            hasCompletedOnboarding = true
                        }
                    } label: {
                        Text(String(localized: "button.done"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 40)

            Spacer()

            TabView(selection: $currentPage) {
                ForEach(pages.indices, id: \.self) { index in
                    VStack(spacing: 0) {
                        Image(systemName: pages[index].icon)
                            .font(.system(size: 80, weight: .light))
                            .foregroundStyle(pages[index].accentColor)
                            .frame(height: 120)

                        Spacer().frame(height: 32)

                        Text(pages[index].title)
                            .font(.title.bold())
                            .multilineTextAlignment(.center)

                        Spacer().frame(height: 16)

                        Text(pages[index].description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                    }
                    .padding(.horizontal, 40)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut(duration: 0.3), value: currentPage)

            Spacer()

            // Page indicators
            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { index in
                    Circle()
                        .fill(index == currentPage ? Color.kanvertaAccent : Color.secondary.opacity(0.3))
                        .frame(width: index == currentPage ? 10 : 7, height: index == currentPage ? 10 : 7)
                }
            }
            .padding(.bottom, 32)
            .animation(.spring, value: currentPage)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "accessibility.pageIndicator \(currentPage + 1) \(pages.count)"))

            // Button
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    if currentPage == pages.count - 1 {
                        hasCompletedOnboarding = true
                    } else {
                        currentPage += 1
                    }
                }
            } label: {
                Text(currentPage == pages.count - 1 ? String(localized: "button.getStarted") : String(localized: "button.next"))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Capsule().fill(Color.kanvertaAccent))
            }
            .accessibilityLabel(currentPage == pages.count - 1 ? String(localized: "button.getStarted") : String(localized: "button.next"))
            .accessibilityHint(currentPage == pages.count - 1
                ? String(localized: "accessibility.onboarding.getStartedHint")
                : String(localized: "accessibility.onboarding.nextHint"))
            .padding(.horizontal, 40)
            .padding(.bottom, 50)
        }
        .background(Color(.systemBackground))
    }
}

private struct OnboardingPage {
    let icon: String
    let title: String
    let description: String
    let accentColor: Color
}
