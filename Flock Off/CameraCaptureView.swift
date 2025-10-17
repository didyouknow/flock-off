import SwiftUI
import AVFoundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import CryptoKit
import AVKit
import Combine

/* PRD: CameraCaptureView — privacy-first capture:
 - Detect camera-like objects (future ML model) or let user manually capture
 - On capture, detect text regions / faces, blur them, save redacted image + metadata
 - Announce a non-identifying TTS message: "Camera detected nearby"
 - Do NOT extract or vocalize license plates
*/
struct CameraCaptureView: View {
    @StateObject private var camera = CameraController()
    @State private var lastSavedURL: URL?
    @State private var showSavedAlert = false

    var body: some View {
        ZStack {
            CameraPreview(session: camera.session)
                .ignoresSafeArea()
            VStack {
                HStack {
                    Spacer()
                    Button(action: camera.toggleTorch) {
                        Image(systemName: camera.isTorchOn ? "bolt.fill" : "bolt.slash")
                            .padding()
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                }
                Spacer()
                HStack {
                    Button(action: camera.capturePhoto) {
                        Circle().strokeBorder(Color.white, lineWidth: 4).frame(width: 78, height: 78)
                            .background(Circle().fill(Color.white.opacity(0.15)))
                    }
                }
                .padding(.bottom, 40)
            }
        }
        .onAppear { camera.configure() }
        .alert("Saved Redacted Photo", isPresented: $showSavedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Saved to \(lastSavedURL?.lastPathComponent ?? "—")")
        }
        .onReceive(camera.$lastSavedURL) { url in
            if let u = url {
                lastSavedURL = u
                showSavedAlert = true
            }
        }
        .navigationTitle("Detect & Report")
        .navigationBarTitleDisplayMode(.inline)
    }
}
