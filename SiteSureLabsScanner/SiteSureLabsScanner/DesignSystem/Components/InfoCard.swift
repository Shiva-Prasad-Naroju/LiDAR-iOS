import SwiftUI

/// A titled, rounded "card" that groups related content on a grouped-background
/// screen. The caller supplies the section title and the content (rows) inside.
///
/// Reusable wherever information needs to be presented as a discrete card.
struct InfoCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16)
        )
    }
}

#Preview {
    InfoCard(title: "Example") {
        Text("Card content goes here.")
    }
    .padding()
}
