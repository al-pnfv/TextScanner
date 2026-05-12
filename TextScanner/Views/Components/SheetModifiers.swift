//
//  SheetModifiers.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import SwiftUI

// Locks a sheet: no drag indicator, no interactive dismiss, no background interaction.
struct LockedSheet: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color(.systemBackground))
            .presentationDragIndicator(.hidden)
            .interactiveDismissDisabled()
            .presentationBackgroundInteraction(.disabled)
    }
}

// Shows a confirmation badge (checkmark + message) with auto-dismiss animation.
struct ConfirmationOverlay: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content
            .overlay {
                if let message {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.green)
                        Text(message)
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    .padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .transition(.scale.combined(with: .opacity))
                }
            }
    }
}

extension View {
    func lockedSheet() -> some View {
        modifier(LockedSheet())
    }

    func confirmationOverlay(message: Binding<String?>) -> some View {
        modifier(ConfirmationOverlay(message: message))
    }
}

// Animates a confirmation message in, then auto-hides after 1.2s.
func showConfirmation(_ text: String, binding: Binding<String?>) {
    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
        binding.wrappedValue = text
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
        withAnimation(.easeOut(duration: 0.3)) {
            binding.wrappedValue = nil
        }
    }
}
