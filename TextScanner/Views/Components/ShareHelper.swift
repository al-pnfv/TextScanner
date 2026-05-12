//
//  ShareHelper.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import UIKit

// Presents UIActivityViewController from the topmost view controller.
enum ShareHelper {
    static func share(_ text: String) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }

        var topVC = root
        while let next = topVC.presentedViewController {
            topVC = next
        }
        let activityVC = UIActivityViewController(
            activityItems: [text],
            applicationActivities: nil
        )
        topVC.present(activityVC, animated: true)
    }
}
