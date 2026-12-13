//
//  ShareCardSheet.swift
//  Orrery
//
//  The preview sheet both share features go through: the orrery polaroid and the planet
//  card are drawn here when the sheet opens, and shared from it as a PNG.
//

import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import UIKit
#endif

enum ShareCard {
    /// Cards are laid out in points and rendered at this many pixels per point.
    static let scale: CGFloat = 3
}

/// What a `ShareCardSheet` shows: everything on one card, frozen when Share is tapped.
protocol ShareCardRequest: Identifiable {
    /// Names the card in the share sheet and to VoiceOver.
    var title: String { get }
    var fileName: String { get }
    /// Draws the card at `ShareCard.scale`, or `nil` if it can't be drawn.
    func render() async -> CGImage?
}

/// The finished card as PNG bytes, handed to the share sheet.
///
/// Raw `Data` in a `DataRepresentation`, rather than a `URL`, a `FileRepresentation`
/// promise or a SwiftUI `Image`: a `URL` exports as a generic file rather than typed image
/// data, several third-party share extensions (WhatsApp among them) fail to resolve a file
/// promise, and `Image` re-renders at display size, losing the card's pixel density.
struct ShareCardImage: Transferable {
    let data: Data
    let fileName: String
    
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.data }
            .suggestedFileName { $0.fileName }
    }
    
    static func pngData(_ image: CGImage) -> Data? {
        #if os(macOS)
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        #else
        UIImage(cgImage: image).pngData()
        #endif
    }
}

/// Previews a share card and offers to share it.
struct ShareCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    let request: any ShareCardRequest
    
    private enum Phase {
        case drawing
        case ready(CGImage, ShareCardImage)
        case failed
    }
    
    @State private var phase = Phase.drawing
    
    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .drawing:
                    ProgressView("Creating image…")
                case let .ready(image, _):
                    Image(decorative: image, scale: ShareCard.scale)
                        .resizable()
                        .scaledToFit()
                        .shadow(radius: 8)
                        .padding()
                        .accessibilityElement()
                        .accessibilityLabel("Share card of \(request.title)")
                case .failed:
                    ContentUnavailableView("Couldn't create the image.", systemImage: "exclamationmark.triangle")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Share")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if case let .ready(image, item) = phase {
                        ShareLink(
                            item: item,
                            preview: SharePreview(
                                request.title,
                                image: Image(decorative: image, scale: ShareCard.scale)
                            )
                        ) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
#if os(macOS)
        // Fits inside the smallest main window.
        .frame(width: 440, height: 660)
#endif
        .task {
            let image = await request.render()
            guard !Task.isCancelled else { return }
            if let image, let data = ShareCardImage.pngData(image) {
                phase = .ready(image, ShareCardImage(data: data, fileName: request.fileName))
            } else {
                phase = .failed
            }
        }
    }
}
