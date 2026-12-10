import SwiftUI

@main
struct ChronieApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 24) {
                    SpriteView(sprite: .miniWatch, unit: 8)
                    Text("CHRONIE")
                        .font(.pixel(24))
                        .foregroundColor(Pal.yellow)
                    Text("YAKINDA")
                        .font(.pixel(10))
                        .foregroundColor(Pal.grey)
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
