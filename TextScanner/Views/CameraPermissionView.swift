//
//  CameraPermissionView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

/// View displayed when camera access has not been granted.
///
/// Shows a camera icon, explanatory message, and an action button:
/// - "Enable Camera" when permission hasn't been requested yet (triggers system dialog)
/// - "Open Settings" when permission was denied (deep-links to app settings)
///
/// Designed for a dark background to match the camera UI aesthetic.
struct CameraPermissionView: View {
    /// The current camera permission state, determines which button to show.
    let permissionState: CameraViewModel.PermissionState

    /// Callback invoked when the user taps the "Enable Camera" button.
    /// Should trigger the system camera permission dialog.
    let onRequestPermission: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Camera icon — large SF Symbol for visual emphasis
            Image(systemName: "camera.fill")
                .font(.system(size: 56))
                .foregroundColor(.white.opacity(0.6))

            // Explanatory text
            VStack(spacing: 8) {
                Text("Camera Access Required")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)

                Text("TextScanner needs access to your camera to scan and recognize text.")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 48)
            }

            // Action button — adapts based on permission state
            if permissionState == .notDetermined {
                // First-time request: triggers the system permission dialog
                Button("Enable Camera") {
                    onRequestPermission()
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundColor(.black)
            } else {
                // Previously denied: deep-links to the app's Settings page
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundColor(.black)
            }
        }
    }
}
