import Foundation
import SwiftUI
import UIKit

enum RouteDiagnostics {
    private static let lock = NSLock()
    private static let fileName = "navi-apex-diagnostics.log"

    private static var fileURL: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = root.appendingPathComponent("NaviApex", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(fileName)
    }

    static func log(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(stamp)] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        let url = fileURL
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: data)
            return
        }
        do {
            let handle = try FileHandle(forWritingTo: url)
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
            try handle.synchronize()
            try handle.close()
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
            if size > 512_000 {
                let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                let tail = String(old.suffix(300_000))
                try? tail.write(to: url, atomically: true, encoding: .utf8)
            }
        } catch {
            // Diagnostics must never interrupt navigation.
        }
    }

    static func report() -> String {
        lock.lock()
        defer { lock.unlock() }
        let contents = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
        return contents.isEmpty ? "Brak zapisanych wpisów diagnostycznych." : contents
    }

    static func clear() {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: fileURL)
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(stamp)] DIAGNOSTYKA: wyczyszczono log\n"
        try? line.write(to: fileURL, atomically: true, encoding: .utf8)
    }
}

struct RouteDiagnosticsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var contents = RouteDiagnostics.report()
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("LOG ZAPISYWANY NA IPHONIE")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.8)
                            .foregroundStyle(ApexGlassPalette.accent)
                        Text("Diagnostyka Navi Apex")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Wpisy są zapisywane od razu do pliku. Jeśli aplikacja się zamknie, uruchom ją ponownie i skopiuj log tutaj.")
                            .font(.system(size: 12))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    ScrollView {
                        Text(contents)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.82))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(12)
                    }
                    .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
                    .frame(maxHeight: .infinity)

                    Button {
                        UIPasteboard.general.string = RouteDiagnostics.report()
                        copied = true
                    } label: {
                        Label(copied ? "Skopiowano log" : "Skopiuj log diagnostyczny", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.black.opacity(0.9))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    Button("Wyczyść log") {
                        RouteDiagnostics.clear()
                        contents = RouteDiagnostics.report()
                        copied = false
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.red.opacity(0.9))
                }
                .padding(18)
            }
            .navigationTitle("Diagnostyka")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .foregroundStyle(ApexGlassPalette.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .tint(ApexGlassPalette.accent)
    }
}
