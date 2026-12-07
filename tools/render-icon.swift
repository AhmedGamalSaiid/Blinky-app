// Renders the app icon from Blinky's own drawing code.
// Run: tools/render-icon.sh
import AppKit
import SwiftUI

struct IconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.62, green: 0.82, blue: 1.0), Color(red: 0.88, green: 0.95, blue: 1.0)],
                                     startPoint: .top, endPoint: .bottom))
            // A far-away hill: the thing you're meant to look at.
            Ellipse()
                .fill(Color(red: 0.56, green: 0.82, blue: 0.62))
                .frame(width: 1300, height: 520)
                .offset(y: 430)
            BlinkyView(mood: .idle, size: 700, iris: Color(red: 0.2, green: 0.5, blue: 0.95))
                .offset(y: 40)
        }
        .frame(width: 824, height: 824)
        .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
        .frame(width: 1024, height: 1024)
    }
}

@main
struct RenderIcon {
    static func main() throws {
        let renderer = ImageRenderer(content: IconView())
        renderer.scale = 1
        guard let cg = renderer.cgImage else { fatalError("render failed") }
        let rep = NSBitmapImageRep(cgImage: cg)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
