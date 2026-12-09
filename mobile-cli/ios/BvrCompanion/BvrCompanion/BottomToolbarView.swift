import SwiftUI

struct BottomToolbarView: View {
    @Environment(MockStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Command indicator
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .foregroundColor(Theme.textSecondary)
                        .font(.system(size: 12))
                    Text("Ready?")
                        .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 12))
                        .foregroundColor(Theme.textSecondary)
                }
                Image(systemName: "circle.grid.3x3.fill")
                    .foregroundColor(Theme.textSecondary)
                    .font(.system(size: 14))
            }
            .padding(.horizontal)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    BottomButton(title: "OPEN\nFILE FINDER", icon: "folder", action: hapticOnly)
                    BottomButton(title: "OPEN\nMODEL", action: toggleModels)
                    BottomButton(title: "SWITCH\nMODEL", action: toggleModels)
                    BottomButton(title: "REFRESH", action: refresh)
                    BottomButton(title: "MORE\nOPTIONS", action: hapticOnly)
                }
                .padding(.horizontal)
            }
        }
        .padding(.bottom, 10)
    }

    private func toggleModels() {
        Haptics.selection()
        withAnimation(.easeInOut(duration: 0.2)) {
            store.modelListExpanded.toggle()
        }
    }

    private func refresh() {
        Haptics.medium()
        store.refreshMCP()
    }

    private func hapticOnly() {
        Haptics.light()
    }
}

struct BottomButton: View {
    var title: String
    var icon: String? = nil
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon = icon {
                    Image(systemName: icon)
                }
                Text(title)
                    .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 10))
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(Theme.primary)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(Theme.surface)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Theme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
