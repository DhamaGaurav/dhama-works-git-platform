import SwiftUI

// White card with the canvas shadow and a 1pt line ring.
struct CardStyle: ViewModifier {
    var radius: CGFloat = Metrics.cardRadius
    func body(content: Content) -> some View {
        content
            .background(Pal.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Pal.line, lineWidth: 1))
            .shadow(color: Pal.shadow, radius: 14, y: 12)
    }
}

extension View {
    func card(radius: CGFloat = Metrics.cardRadius) -> some View { modifier(CardStyle(radius: radius)) }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(Type.text(11, .bold))
            .tracking(0.9)
            .foregroundStyle(Pal.muted)
    }
}

// Public / Private chip.
struct VisibilityChip: View {
    let isPublic: Bool
    var body: some View {
        Text(isPublic ? "Public" : "Private")
            .font(Type.text(11, .bold))
            .foregroundStyle(isPublic ? Pal.pubInk : Pal.privInk)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(isPublic ? Pal.pubBg : Pal.privBg, in: Capsule())
    }
}

// Accent pill button (Add, Track, Connect, Save, Done).
struct PillButton: View {
    let title: String
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Type.text(15, .bold))
                .foregroundStyle(enabled ? Pal.accentInk : Pal.faint)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .frame(minHeight: 40)
                .background(enabled ? Pal.accent : Pal.seg, in: Capsule())
        }
        .disabled(!enabled)
    }
}

// Round back button used in top bars.
struct BackCircle: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Pal.ink)
                .frame(width: 36, height: 36)
                .background(Pal.card, in: Circle())
                .overlay(Circle().stroke(Pal.line, lineWidth: 1))
        }
        .accessibilityLabel("Back")
    }
}

// Round icon button (close, more).
struct IconCircle: View {
    let systemName: String
    let label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Pal.ink)
                .frame(width: 36, height: 36)
                .background(Pal.card, in: Circle())
                .overlay(Circle().stroke(Pal.line, lineWidth: 1))
        }
        .accessibilityLabel(label)
    }
}

// Footer capsule: 66pt high, fully rounded, inset 20pt, sitting 28pt above the bottom edge.
struct FooterCapsule<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) {
            content
        }
            .padding(.horizontal, 20)
            .frame(height: Metrics.footerHeight)
            .frame(maxWidth: .infinity)
            .background(Pal.card, in: Capsule())
            .overlay(Capsule().stroke(Pal.line, lineWidth: 1))
            .shadow(color: Pal.shadow, radius: 14, y: 10)
            .padding(.horizontal, Metrics.footerInset)
            .padding(.bottom, Metrics.footerLift)
    }
}

// Segmented control on the seg background.
struct Segmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { i in
                let (value, title) = options[i]
                let on = value == selection
                Button {
                    selection = value
                } label: {
                    Text(title)
                        .font(Type.text(13, on ? .bold : .semibold))
                        .foregroundStyle(on ? Pal.ink : Pal.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(on ? Pal.card : Color.clear, in: Capsule())
                        .overlay(Capsule().stroke(on ? Pal.line : Color.clear, lineWidth: 1))
                }
            }
        }
        .padding(4)
        .background(Pal.seg, in: Capsule())
    }
}

// Dropdown for a choice (no typing). Shows the current value and opens a menu.
struct Dropdown<T: Hashable>: View {
    let label: String
    let options: [(T, String)]
    @Binding var selection: T

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { i in
                Button(options[i].1) { selection = options[i].0 }
            }
        } label: {
            HStack(spacing: 6) {
                Text(currentTitle)
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.ink)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Pal.muted)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Pal.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Pal.line, lineWidth: 1))
            .accessibilityLabel("\(label): \(currentTitle)")
        }
    }

    private var currentTitle: String {
        options.first { $0.0 == selection }?.1 ?? ""
    }
}

// Checkbox, 24pt.
struct Checkbox: View {
    let on: Bool
    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(on ? Pal.accent : Color.clear)
            .frame(width: 24, height: 24)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(on ? Pal.accent : Pal.faint, lineWidth: 1.5)
            )
            .overlay {
                if on {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Pal.accentInk)
                }
            }
    }
}

// Kind band: 3pt in the repo's lane colour across the top edge. It curves down the top corners and
// fades out along the sides with a mask that is opaque at the top and clear about 44pt down.
struct KindBand: View {
    let color: Color
    var body: some View {
        color
            .frame(height: 44)
            .mask(
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
            )
            .frame(height: 3)
            .clipped()
    }
}

// 14-day sparkline in the lane colour.
struct Sparkline: View {
    let values: [Int]
    let color: Color
    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            let maxV = Double(max(values.max() ?? 1, 1))
            var path = Path()
            for (i, v) in values.enumerated() {
                let x = size.width * CGFloat(i) / CGFloat(values.count - 1)
                let y = size.height - size.height * CGFloat(Double(v) / maxV) * 0.9 - 2
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.stroke(path, with: .color(color), lineWidth: 1.5)
        }
    }
}

// Branch preview on a repo card: the first lanes of the graph in a 64 × 56 box.
struct MiniGraph: View {
    let commits: [Commit]
    let dark: Bool

    var body: some View {
        Canvas { ctx, _ in
            let rowH: CGFloat = 8
            let scale: CGFloat = 0.42
            func p(_ lane: Int, _ row: Int) -> CGPoint {
                CGPoint(x: CGFloat(GraphGeometry.x(lane)) * scale + 4, y: CGFloat(row) * rowH + 5)
            }
            for (row, c) in commits.prefix(7).enumerated() {
                for link in c.links where link.row < 7 {
                    var path = Path()
                    path.move(to: p(c.lane, row))
                    path.addLine(to: p(link.lane, link.row))
                    ctx.stroke(path, with: .color(branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)), lineWidth: 1.5)
                }
            }
            for (row, c) in commits.prefix(7).enumerated() {
                let center = p(c.lane, row)
                let dot = Path(ellipseIn: CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5))
                ctx.fill(dot, with: .color(branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)))
            }
        }
        .frame(width: 64, height: 56)
    }
}
