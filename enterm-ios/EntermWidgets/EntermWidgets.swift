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
private let alive = dark(.add), asking = dark(.need), quiet = dark(.text2), strong = dark(.text1)

private extension AgentActivityAttributes.ContentState {
    /// What needs the person speaks first; its colour and symbol are the ones the app uses.
    var color: Color { waiting > 0 ? asking : alive }
    var symbol: String { waiting > 0 ? Icon.needsApproval : Icon.terminal }
}

struct AgentActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AgentActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(spacing: Space.s) {
                    Place(mac: context.attributes.mac)
                    Spacer(minLength: Space.m)
                    Seen(at: context.state.updatedAt, isOld: context.isStale)
                }
                Lead(state: context.state)
            }
            .padding(Space.page)
            .activityBackgroundTint(dark(.page).opacity(0.94))
            .activitySystemActionForegroundColor(strong)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Place(mac: context.attributes.mac).padding(.leading, Space.s)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Seen(at: state.updatedAt, isOld: false).padding(.trailing, Space.s)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Lead(state: state).padding(.horizontal, Space.s).padding(.top, Space.m).padding(.bottom, Space.s)
                }
            } compactLeading: {
                Mark(color: state.color).padding(.leading, Space.xs)
            } compactTrailing: {
                Text(verbatim: "\(state.waiting > 0 ? state.waiting : state.working)")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(state.color)
                    .padding(.trailing, Space.xs)
            } minimal: {
                Image(systemName: state.symbol).font(.footnote.weight(.semibold)).foregroundStyle(state.color)
            }
            .keylineTint(state.color)
        }
    }
}

/// The app's sign, small.
private struct Mark: View {
    let color: Color
    var body: some View {
        Text(verbatim: "❯_").font(.system(.footnote, design: .monospaced).weight(.bold)).foregroundStyle(color).accessibilityLabel(Text(verbatim: "Enterm"))
    }
}

/// Whose agents these are.
private struct Place: View {
    let mac: String
    var body: some View {
        HStack(spacing: Space.s) {
            Mark(color: asking)
            Text(verbatim: mac).font(.footnote.weight(.medium)).foregroundStyle(quiet).lineLimit(1)
        }
    }
}

/// When this was so. iOS keeps the picture while the app sleeps, so an old one says that it is the last known.
private struct Seen: View {
    let at: Date
    let isOld: Bool
    var body: some View {
        HStack(spacing: Space.xs) {
            if isOld { Text("Son Bilgi") }
            Text(at, style: .time).monospacedDigit()
        }
        .font(.footnote).foregroundStyle(quiet).lineLimit(1).fixedSize()
    }
}

/// The session that matters most, large, and how many there are beside it.
private struct Lead: View {
    let state: AgentActivityAttributes.ContentState
    var body: some View {
        HStack(spacing: Space.l) {
            Image(systemName: state.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(state.color)
                .frame(width: Height.touch, height: Height.touch)
                .background(state.color.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.inner, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(verbatim: state.lead).font(.headline).foregroundStyle(strong).lineLimit(1)
                Text(verbatim: state.leadStatus).font(.subheadline.weight(.medium)).foregroundStyle(state.color).lineLimit(1)
            }
            Spacer(minLength: Space.s)
            // One agent is already named; numbers begin with the second.
            if state.working + state.waiting > 1 {
                HStack(spacing: Space.s) {
                    if state.waiting > 0 { Count(number: state.waiting, symbol: Icon.needsApproval, color: asking).accessibilityLabel(Text("\(String(state.waiting)) Onay Bekliyor")) }
                    if state.working > 0 { Count(number: state.working, symbol: Icon.running, color: alive).accessibilityLabel(Text("\(String(state.working)) Çalışıyor")) }
                }
            }
        }
    }
}

private struct Count: View {
    let number: Int
    let symbol: String
    let color: Color
    var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: symbol).font(.caption2).imageScale(.small).foregroundStyle(color)
            Text(verbatim: "\(number)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(strong)
        }
        .padding(.horizontal, Space.m)
        .frame(height: Height.line)
        .background(Color.white.opacity(0.10), in: Capsule())
        .accessibilityElement(children: .ignore)
    }
}
