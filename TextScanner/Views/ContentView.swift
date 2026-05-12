//
//  ContentView.swift
//  TextScanner
//
//  Created by Alexander Panfilov on 12/05/2026.
//

import SwiftUI
import SwiftData

// Root view: routes between permission screen and camera scanning interface.
struct ContentView: View {
    @State private var viewModel = CameraViewModel()
    @Environment(\.scenePhase) private var scenePhase

    @State private var showHistory = false
    @State private var showLanguage = false
    @Query private var savedRecords: [ScanRecord]

    var body: some View {
        ZStack {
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
            if newPhase == .active {
                viewModel.checkPermission()
            }
        }
        .onChange(of: viewModel.permissionState) { _, newState in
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

    @ViewBuilder
    private var cameraContent: some View {
        ZStack {
            CameraPreviewView(
                session: viewModel.cameraService.captureSession,
                recognizedRegions: viewModel.recognizedRegions
            )
            .ignoresSafeArea()

            VStack {
                topBar
                Spacer()
                bottomControls
            }
        }
    }

    // Language and history buttons.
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

    // Zoom selector and capture button.
    private var bottomControls: some View {
        VStack(spacing: 20) {
            if !viewModel.availableZoomLevels.isEmpty {
                ZoomControlView(
                    levels: viewModel.availableZoomLevels,
                    currentLevel: viewModel.currentZoomLevel,
                    onSelect: { level in
                        viewModel.setZoomLevel(level)
                    }
                )
            }

            CaptureButton(isActive: viewModel.hasDetectedText, isCapturing: viewModel.isCapturing) {
                viewModel.captureText()
            }
            .padding(.bottom, 30)
        }
    }
}
