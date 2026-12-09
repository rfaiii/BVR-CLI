import SwiftUI

struct ModelListView: View {
    @Environment(MockStore.self) private var store

    var body: some View {
        @Bindable var store = store

        VStack(spacing: 0) {
            // Header for the selected model
            Button(action: {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.modelListExpanded.toggle()
                }
            }) {
                HStack {
                    Text(store.currentModelName)
                        .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 14))
                        .foregroundColor(Theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(store.modelListExpanded ? 90 : 0))
                        .foregroundColor(Theme.textSecondary)
                }
                .padding()
                .background(Theme.surface)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("model-list-header")
            
            if store.modelListExpanded {
                Divider().background(Theme.border)
                
                // List of models
                VStack(spacing: 0) {
                    ForEach(store.models) { model in
                        modelRow(model)
                        
                        if model.id != store.models.last?.id {
                            Divider().background(Theme.border).padding(.leading)
                        }
                    }
                }
                .background(Theme.surface)
                
                Divider().background(Theme.border)
                
                // Plugin models at the bottom
                VStack(spacing: 0) {
                    ForEach(store.pluginModels) { model in
                        HStack {
                            Image(systemName: "folder")
                                .foregroundColor(Theme.primary)
                                .font(.system(size: 14))
                            Text(model.name)
                                .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 14))
                                .foregroundColor(Theme.textSecondary)
                            Spacer()
                            Image(systemName: model.status.iconName)
                                .foregroundColor(model.status.iconColor)
                                .font(.system(size: 10))
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                    }
                }
                .background(Theme.surface)
            }
        }
        // Swipe the open list down to close it, the way a sheet collapses.
        .onSwipe(.down, threshold: 40) {
            guard store.modelListExpanded else { return }
            Haptics.light()
            withAnimation(.easeInOut(duration: 0.2)) {
                store.modelListExpanded = false
            }
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.border, lineWidth: 1)
        )
        .padding(.horizontal)
    }

    @ViewBuilder
    private func modelRow(_ model: AIModel) -> some View {
        let isSelected = model.name == store.currentModelName
        Button {
            guard !isSelected else { return }
            Haptics.selection()
            store.currentModelName = model.name
        } label: {
            HStack {
                Text(model.name)
                    .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 14))
                    .foregroundColor(isSelected ? Theme.primary : Theme.textSecondary)
                if let subtitle = model.subtitle {
                    Text(subtitle)
                        .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 14))
                        .foregroundColor(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: model.status.iconName)
                    .foregroundColor(model.status.iconColor)
                    .font(.system(size: 14))
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
