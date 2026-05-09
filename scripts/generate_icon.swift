#!/usr/bin/env swift
// Run from project root:  swift scripts/generate_icon.swift
//
// Renders the Splay app icon in all sizes the macOS asset catalog expects
// and writes them to Splay/Resources/Assets.xcassets/AppIcon.appiconset/.

import SwiftUI
import AppKit

struct AppIcon: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            // Coral → amber gradient
            LinearGradient(
                stops: [
                    .init(color: Color(red: 1.00, green: 0.50, blue: 0.28), location: 0.0),
                    .init(color: Color(red: 1.00, green: 0.62, blue: 0.32), location: 0.45),
                    .init(color: Color(red: 1.00, green: 0.78, blue: 0.42), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Top-left soft highlight for dimensionality
            RadialGradient(
                colors: [Color.white.opacity(0.22), .clear],
                center: UnitPoint(x: 0.25, y: 0.18),
                startRadius: 0,
                endRadius: size * 0.55
            )

            // Three cards splaying out
            ZStack {
                card(rotation: -16, offsetX: -size * 0.10, offsetY: size * 0.02, opacity: 0.55)
                card(rotation:   0, offsetX:  0,            offsetY: 0,           opacity: 0.78)
                card(rotation:  16, offsetX:  size * 0.10,  offsetY: size * 0.02, opacity: 1.0)
            }
            .scaleEffect(0.95)
        }
        .frame(width: size, height: size)
    }

    func card(rotation: Double, offsetX: CGFloat, offsetY: CGFloat, opacity: Double) -> some View {
        RoundedRectangle(cornerRadius: size * 0.07, style: .continuous)
            .fill(Color.white.opacity(opacity))
            .frame(width: size * 0.36, height: size * 0.50)
            .rotationEffect(.degrees(rotation))
            .offset(x: offsetX, y: offsetY)
            .shadow(color: .black.opacity(0.20), radius: size * 0.025, x: 0, y: size * 0.012)
    }
}

let outDir = URL(fileURLWithPath: "Splay/Resources/Assets.xcassets/AppIcon.appiconset")
let entries: [(name: String, size: CGFloat)] = [
    ("icon_16x16.png",       16),
    ("icon_16x16@2x.png",    32),
    ("icon_32x32.png",       32),
    ("icon_32x32@2x.png",    64),
    ("icon_128x128.png",    128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png",    256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png",    512),
    ("icon_512x512@2x.png", 1024)
]

MainActor.assumeIsolated {
    for entry in entries {
        let view = AppIcon(size: entry.size).frame(width: entry.size, height: entry.size)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1.0

        guard let nsImage = renderer.nsImage else {
            FileHandle.standardError.write("Failed to render \(entry.name)\n".data(using: .utf8)!)
            continue
        }
        guard let tiff = nsImage.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write("PNG encoding failed for \(entry.name)\n".data(using: .utf8)!)
            continue
        }

        let url = outDir.appendingPathComponent(entry.name)
        do {
            try png.write(to: url)
            print("✓ \(entry.name) (\(Int(entry.size))×\(Int(entry.size)))")
        } catch {
            FileHandle.standardError.write("Write failed for \(entry.name): \(error)\n".data(using: .utf8)!)
        }
    }
}
