import SwiftUI

struct ChatView: View {
    @Environment(MockStore.self) private var store

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(store.messages) { message in
                        bubble(for: message)
                            .id(message.id)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            // A drag on the transcript closes the keyboard, matching the
            // system apps, and long-press text can be selected on a phone.
            .scrollDismissesKeyboard(.interactively)
            .textSelection(.enabled)
            .onChange(of: store.messages.count) {
                scrollToLatest(proxy, animated: true)
            }
            .overlay(alignment: .bottomTrailing) {
                if store.messages.count > 1 {
                    scrollToBottomButton(proxy)
                }
            }
        }
    }

    @ViewBuilder
    private func bubble(for message: ChatMessage) -> some View {
        HStack {
            if message.isUser {
                Spacer()
                bubbleBody(message, tint: Theme.surface, text: Theme.textPrimary, stroke: Theme.border)
                    .padding(.leading, 40)
                    .contextMenu {
                        Button {
                            Clipboard.copy(message.text)
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                        ShareLink(item: message.text) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
            } else {
                bubbleBody(message, tint: .clear, text: Theme.primary, stroke: Theme.primary.opacity(0.3))
                    .padding(.trailing, 40)
                    .contextMenu {
                        Button {
                            Clipboard.copy(message.text)
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                        ShareLink(item: message.text) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
                Spacer()
            }
        }
    }

    private func bubbleBody(_ message: ChatMessage,
                            tint: Color,
                            text: Color,
                            stroke: Color) -> some View {
        Text(message.text)
            .font(.custom("JetBrainsMonoNerdFontMono-Regular", size: 14))
            .padding()
            .background(tint)
            .foregroundColor(text)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(stroke, lineWidth: 1)
            )
    }

    private func scrollToBottomButton(_ proxy: ScrollViewProxy) -> some View {
        Button {
            Haptics.light()
            scrollToLatest(proxy, animated: true)
        } label: {
            Image(systemName: "chevron.down")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.primary)
                .padding(10)
                .background(Theme.surface)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.trailing, 16)
        .padding(.bottom, 8)
        .accessibilityLabel("Scroll to latest message")
    }

    private func scrollToLatest(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let last = store.messages.last else { return }
        if animated {
            withAnimation {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}
