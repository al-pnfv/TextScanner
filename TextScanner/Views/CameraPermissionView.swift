//
//  CameraPermissionView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI

// Shows camera permission request or Settings deep-link when access is denied.
struct CameraPermissionView: View {
    let permissionState: CameraViewModel.PermissionState
    let onRequestPermission: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "camera.fill")
                .font(.system(size: 56))
                .foregroundColor(.white.opacity(0.6))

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

            if permissionState == .notDetermined {
                Button("Enable Camera") {
                    onRequestPermission()
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundColor(.black)
            } else {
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
