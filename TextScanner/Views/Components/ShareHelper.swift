//
//  ShareHelper.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 13/05/2026.
//

import UIKit

enum ShareHelper {
    static func share(_ text: String) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }

        // need to walk all the way up otherwise it crashes on sheets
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
