import SwiftUI
import WidgetKit

// "GolfCard": the little program iOS runs to DRAW the Lock Screen card (iPhone and iPad). It only draws what the
// app hands it (Shared/GolfCardAttributes.swift) and knows the two buttons (Shared/GolfCardIntents.swift) — it
// reads and writes nothing itself. A tap on − or + runs inside the app, never here.
@main
struct GolfCardBundle: WidgetBundle {
    var body: some Widget {
        GolfCardLive()
    }
}
