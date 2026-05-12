//
//  TextScannerApp.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import SwiftData

@main
struct TextScannerApp: App {
    /// Adaptor that enforces portrait-only orientation across the entire app.
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: ScanRecord.self)
    }
}

/// App delegate used to lock the interface to portrait orientation.
/// This complements the Info.plist setting and ensures no rotation occurs
/// even when the device is held in landscape.
class AppDelegate: NSObject, UIApplicationDelegate {
    /// Returns the set of allowed interface orientations for the app.
    /// Restricted to portrait only to provide a consistent camera scanning experience.
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        .portrait
    }
}
