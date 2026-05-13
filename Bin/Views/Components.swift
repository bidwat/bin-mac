import SwiftUI

// MARK: - TypeLabel

struct TypeLabel: View {
    let type: ItemType
    var size: CGFloat = 9

    var body: some View {
        Text(type.label)
            .font(DS.mono(size))
            .foregroundStyle(DS.typeColor(type))
            .tracking(0.9)
    }
}

// MARK: - ActionDot

struct ActionDot: View {
    let actionability: Actionability

    var body: some View {
        let color = DS.actionColor(actionability)
        Circle()
            .fill(actionability == .never ? Color.clear : color)
            .frame(width: 5, height: 5)
            .overlay(
                Circle().stroke(
                    actionability == .never ? DS.rule : color,
                    lineWidth: 1
                )
            )
    }
}

// MARK: - PlaceholderImage

private let palettes: [(hue: Double, sat: Double)] = [
    (220, 0.18), (30, 0.22), (160, 0.14),
    (0, 0.12),   (270, 0.14), (45, 0.20),
]

struct PlaceholderImage: View {
    let paletteIndex: Int
    var cornerRadius: CGFloat = 0

    private var pal: (hue: Double, sat: Double) { palettes[paletteIndex % palettes.count] }
    private var bg: Color { Color(hue: pal.hue / 360, saturation: pal.sat, brightness: 0.88) }
    private var fg: Color { Color(hue: pal.hue / 360, saturation: pal.sat, brightness: 0.52) }

    var body: some View {
        ZStack {
            bg
            // Cross-hatch pattern approximation via canvas
            Canvas { ctx, size in
                var path = Path()
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    x += 8
                }
                ctx.stroke(path, with: .color(fg.opacity(0.25)), lineWidth: 0.5)
            }
            // Camera icon
            Image(systemName: "photo")
                .font(.system(size: 12))
                .foregroundStyle(fg.opacity(0.5))
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - ItemImage — uses AsyncImage when URL is present, PlaceholderImage otherwise

struct ItemImage: View {
    let attachment: ImageAttachment
    var cornerRadius: CGFloat = 4

    var body: some View {
        if let url = attachment.url {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                case .failure, .empty:
                    PlaceholderImage(paletteIndex: attachment.paletteIndex, cornerRadius: cornerRadius)
                @unknown default:
                    PlaceholderImage(paletteIndex: attachment.paletteIndex, cornerRadius: cornerRadius)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            PlaceholderImage(paletteIndex: attachment.paletteIndex, cornerRadius: cornerRadius)
        }
    }
}

// MARK: - ImageStack (feed card thumbnail)

struct ImageStack: View {
    let images: [ImageAttachment]
    private let w: CGFloat = 44
    private let h: CGFloat = 44
    private let offset: CGFloat = 4
    private var count: Int { min(images.count, 3) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { i in
                let rev = count - 1 - i
                let shift = CGFloat(rev) * offset
                ItemImage(attachment: images[i], cornerRadius: 4)
                    .frame(width: w, height: h)
                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                    .offset(x: shift, y: shift)
                    .zIndex(Double(i))
            }
        }
        .frame(
            width: w + CGFloat(count - 1) * offset,
            height: h + CGFloat(count - 1) * offset
        )
    }
}

// MARK: - FeedCard

struct FeedCard: View {
    let item: BinItem
    var dividerColor: Color = DS.rule

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            // Top row
            HStack(alignment: .center, spacing: 7) {
                ActionDot(actionability: item.actionability)
                TypeLabel(type: item.type)
                if item.hasImages {
                    HStack(spacing: 3) {
                        Image(systemName: "photo")
                            .font(.system(size: 7))
                            .foregroundStyle(DS.muted)
                        Text("\(item.images.count)")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                    }
                }
                Spacer()
                Text("\(item.ageText) ago")
                    .font(DS.mono(8))
                    .foregroundStyle(Color(hex: "B8B5AE"))
                    .tracking(0.4)
            }

            // Body row
            HStack(alignment: .top, spacing: 10) {
                Text(item.displayText)
                    .font(DS.sans(13.5))
                    .foregroundStyle(DS.ink)
                    .lineSpacing(3)
                    .lineLimit(item.hasImages ? 2 : 3)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if item.hasImages {
                    ImageStack(images: item.images)
                }
            }
        }
        .padding(.vertical, 18)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(dividerColor)
                .frame(height: 1)
        }
    }
}

// MARK: - Processing skeleton card

struct ProcessingCard: View {
    @State private var shimmer = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(DS.rule)
                    .frame(width: 32, height: 10)
                    .opacity(shimmer ? 0.4 : 1)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: "EDE9E0"))
                    .frame(width: 20, height: 10)
                    .opacity(shimmer ? 0.4 : 1)
            }
            HStack {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: "EDE9E0"))
                    .frame(width: 200, height: 10)
                    .opacity(shimmer ? 0.4 : 1)
                Text("processing")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.accent)
            }
        }
        .padding(.vertical, 18)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                shimmer = true
            }
        }
    }
}

// MARK: - Custom Tab Bar

enum BinTab { case feed, collections, digest }

struct CustomTabBar: View {
    @Binding var selected: BinTab
    var bg: Color = DS.bg

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.feed,        icon: "list.dash",         label: "FEED")
            tabButton(.collections, icon: "square.grid.2x2",   label: "COLLECTIONS")
            tabButton(.digest,      icon: "moon",              label: "DIGEST")
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 26)
        .background(bg)
        .overlay(alignment: .top) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
    }

    private func tabButton(_ tab: BinTab, icon: String, label: String) -> some View {
        let active = selected == tab
        return Button {
            selected = tab
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(active ? DS.ink : DS.muted)
                Text(label)
                    .font(DS.mono(7.5))
                    .foregroundStyle(active ? DS.ink : DS.muted)
                    .tracking(0.8)
                    .fontWeight(active ? .medium : .regular)
                RoundedRectangle(cornerRadius: 1)
                    .fill(DS.accent)
                    .frame(width: active ? 14 : 0, height: 1.5)
                    .animation(.easeInOut(duration: 0.2), value: active)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 11)
        }
        .buttonStyle(.plain)
    }
}
