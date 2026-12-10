import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ChronieLiveBundle: WidgetBundle {
    var body: some Widget {
        ChronieLiveActivity()
    }
}

struct ChronieLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChronieAttributes.self) { _ in
            Text("CHRONIE")
                .font(.pixel(12))
                .foregroundColor(Pal.yellow)
                .padding(14)
                .activityBackgroundTint(.black)
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text("CHRONIE").font(.pixel(12)).foregroundColor(Pal.yellow)
                }
            } compactLeading: {
                SpriteView(sprite: .miniWatch, unit: 2)
            } compactTrailing: {
                Text("0:00").font(.mini(15)).foregroundColor(Pal.yellow)
            } minimal: {
                SpriteView(sprite: .miniWatch, unit: 1.5)
            }
        }
    }
}
