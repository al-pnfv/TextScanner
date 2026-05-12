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
    // Forces portrait-only orientation.
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: ScanRecord.self)
    }
}

// Locks interface to portrait orientation.
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        .portrait
    }
}
