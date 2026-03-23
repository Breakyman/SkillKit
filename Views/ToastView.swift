import SwiftUI

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let isError: Bool

    static func success(_ message: String) -> ToastMessage {
        ToastMessage(message: message, isError: false)
    }

    static func error(_ message: String) -> ToastMessage {
        ToastMessage(message: message, isError: true)
    }
}

struct ToastView: View {
    let toast: ToastMessage

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(toast.isError ? .red : .green)
            Text(toast.message)
                .font(.callout)
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
    }
}

struct ToastModifier: ViewModifier {
    @Binding var toast: ToastMessage?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast {
                    ToastView(toast: toast)
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: toast)
            .onChange(of: toast) {
                guard toast != nil else { return }
                Task {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    withAnimation { self.toast = nil }
                }
            }
    }
}

extension View {
    func toast(_ item: Binding<ToastMessage?>) -> some View {
        modifier(ToastModifier(toast: item))
    }
}
