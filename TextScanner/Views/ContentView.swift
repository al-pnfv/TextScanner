//
//  ContentView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import SwiftData

/// Root view of the TextScanner app.
///
/// Displays a black screen initially, then routes to either:
/// - The camera permission request view (when access is not granted)
/// - The live camera scanning view (when access is granted)
///
/// Handles permission lifecycle including re-checking when the app
/// returns from Settings and auto-starting the camera when granted.
struct ContentView: View {
    /// The camera view model managing permission, capture, and recognition state.
    @State private var viewModel = CameraViewModel()

    /// Tracks the app's foreground/background state for permission re-checking.
    @Environment(\.scenePhase) private var scenePhase

    @State private var showHistory = false
    @State private var showLanguage = false
    @Query private var savedRecords: [ScanRecord]

    var body: some View {
        ZStack {
            // Black background shown while loading and behind all content
            Color.black.ignoresSafeArea()

            switch viewModel.permissionState {
            case .granted:
                cameraContent
            case .notDetermined, .denied:
                CameraPermissionView(
                    permissionState: viewModel.permissionState,
                    onRequestPermission: {
                        Task { await viewModel.requestPermission() }
                    }
                )
            }
        }
        .onAppear {
            viewModel.checkPermission()
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Re-check permission when returning from Settings
            if newPhase == .active {
                viewModel.checkPermission()
            }
        }
        .onChange(of: viewModel.permissionState) { _, newState in
            // Auto-start camera as soon as permission is granted
            if newState == .granted {
                viewModel.startCamera()
            }
        }
        .onDisappear {
            viewModel.stopCamera()
        }
        .sheet(isPresented: $viewModel.showCapturedSheet) {
            CapturedTextView(capturedText: viewModel.capturedText)
        }
        .sheet(isPresented: $showHistory) {
            ScanHistoryView()
        }
        .sheet(isPresented: $showLanguage) {
            LanguageSelectionView(selectedLanguages: $viewModel.selectedLanguages)
        }
    }

    // MARK: - Camera Content

    /// The main camera scanning interface shown when camera access is granted.
    ///
    /// Layers from bottom to top:
    /// 1. Full-screen camera preview with text highlight overlays
    /// 2. Top bar: language button (left) and history button (right)
    /// 3. Bottom controls: zoom level selector and capture button
    @ViewBuilder
    private var cameraContent: some View {
        ZStack {
            // Camera preview fills the entire screen, extending behind safe areas
            CameraPreviewView(
                session: viewModel.cameraService.captureSession,
                recognizedRegions: viewModel.recognizedRegions
            )
            .ignoresSafeArea()

            // Overlay controls respect safe area insets
            VStack {
                // Top toolbar: language and history buttons
                topBar
                Spacer()
                // Bottom controls: zoom selector and capture button
                bottomControls
            }
        }
    }

    /// Top bar containing the language selection and scan history buttons.
    /// Both are circular buttons positioned at the left and right edges.
    private var topBar: some View {
        HStack {
            CircleButton(systemImage: "globe", isActive: !viewModel.selectedLanguages.isEmpty) {
                showLanguage = true
            }
            Spacer()
            CircleButton(systemImage: "doc.text", isActive: !savedRecords.isEmpty) {
                showHistory = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// Bottom control area containing the zoom level picker and capture button.
    private var bottomControls: some View {
        VStack(spacing: 20) {
            // Zoom control — only shown when zoom levels are detected
            if !viewModel.availableZoomLevels.isEmpty {
                ZoomControlView(
                    levels: viewModel.availableZoomLevels,
                    currentLevel: viewModel.currentZoomLevel,
                    onSelect: { level in
                        viewModel.setZoomLevel(level)
                    }
                )
            }

            // Capture button — active only when text is detected
            CaptureButton(isActive: viewModel.hasDetectedText, isCapturing: viewModel.isCapturing) {
                viewModel.captureText()
            }
            .padding(.bottom, 30)
        }
    }
}
