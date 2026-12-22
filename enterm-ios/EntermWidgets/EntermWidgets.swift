import ActivityKit
import SwiftUI
import WidgetKit

@main
struct EntermWidgets: WidgetBundle {
    var body: some Widget { AgentActivityWidget() }
}

/// The dark side of the shared colours: a Live Activity draws outside the app's theme, on any wallpaper.
private func dark(_ tone: Tone) -> Color {
    Color(red: Double((tone.dark >> 16) & 0xff) / 255, green: Double((tone.dark >> 8) & 0xff) / 255, blue: Double(tone.dark & 0xff) / 255)
}
private let alive = dark(.add), asking = dark(.need)

struct AgentActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AgentActivityAttributes.self) { context in
            LockScreenView(state: context.state, mac: context.attributes.mac)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(state.working)", systemImage: Icon.working).foregroundStyle(alive)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if state.waiting > 0 { Label("\(state.waiting)", systemImage: Icon.waiting).foregroundStyle(asking) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(state.lead) · \(state.leadStatus)").font(.footnote).lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: Icon.working).foregroundStyle(alive)
            } compactTrailing: {
                Text(state.waiting > 0 ? "\(state.waiting)!" : "\(state.working)")
                    .foregroundStyle(state.waiting > 0 ? asking : alive)
            } minimal: {
                Image(systemName: state.waiting > 0 ? Icon.waiting : Icon.working)
                    .foregroundStyle(state.waiting > 0 ? asking : alive)
            }
        }
    }
}

private struct LockScreenView: View {
    let state: AgentActivityAttributes.ContentState
    let mac: String
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                Text("Enterm · \(mac)").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(state.updatedAt, style: .time).font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: Space.l) {
                Label("\(state.working) Çalışıyor", systemImage: Icon.working).foregroundStyle(alive)
                if state.waiting > 0 {
                    Label("\(state.waiting) Onay Bekliyor", systemImage: Icon.waiting).foregroundStyle(asking)
                }
            }
            .font(.subheadline.weight(.semibold))
            Text("\(state.lead) · \(state.leadStatus)").font(.footnote).foregroundStyle(.white).lineLimit(1)
        }
        .padding(Space.m)
    }
}
