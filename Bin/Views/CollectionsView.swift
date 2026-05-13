import SwiftUI

struct CollectionsView: View {
    @Environment(AppState.self) private var appState
    var onDetail: (BinItem) -> Void
    var onViewAll: (BinCollection) -> Void

    @State private var expanded: String? = nil

    var body: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                collHeader

                Divider().overlay(DS.rule)

                ScrollView {
                    LazyVStack(spacing: 0) {
                        if appState.collections.isEmpty {
                            Text("Collections are building…")
                                .font(DS.serif(15, italic: true))
                                .foregroundStyle(DS.muted)
                                .padding(.top, 32)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 20)
                        }
                        ForEach(appState.collections) { col in
                            CollectionRow(
                                collection: col,
                                items: appState.items.filter { $0.type == col.type },
                                isExpanded: expanded == col.id,
                                onToggle: { expanded = expanded == col.id ? nil : col.id },
                                onItem: onDetail,
                                onViewAll: { onViewAll(col) }
                            )
                        }
                    }
                    .onAppear { Task { await appState.loadCollections() } }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }
        }
    }

    private var collHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Collections")
                .font(DS.serif(30, italic: true))
                .fontWeight(.bold)
                .foregroundStyle(DS.ink)
                .tracking(-0.3)
            Text("AI-generated, updated as you add")
                .font(DS.sans(12))
                .foregroundStyle(DS.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 14)
    }
}

private struct CollectionRow: View {
    let collection: BinCollection
    let items: [BinItem]
    let isExpanded: Bool
    let onToggle: () -> Void
    let onItem: (BinItem) -> Void
    let onViewAll: () -> Void

    private var previewItems: [BinItem] { Array(items.prefix(3)) }

    var body: some View {
        VStack(spacing: 0) {
            // Header row
            Button(action: onToggle) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            TypeLabel(type: collection.type, size: 9)
                            Text("\(collection.count) items")
                                .font(DS.mono(8))
                                .foregroundStyle(Color(hex: "B8B5AE"))
                        }
                        Text(collection.label)
                            .font(DS.sans(15))
                            .fontWeight(.medium)
                            .foregroundStyle(DS.ink)
                        HStack(spacing: 6) {
                            ForEach(collection.subCollections, id: \.self) { sub in
                                Text(sub)
                                    .font(DS.mono(8))
                                    .foregroundStyle(DS.muted)
                                    .tracking(0.3)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(DS.ruleHex)
                                    .cornerRadius(3)
                            }
                        }
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10))
                        .foregroundStyle(DS.muted)
                }
                .padding(.vertical, 18)
            }
            .buttonStyle(.plain)

            // Expanded items
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(previewItems) { item in
                        Button { onItem(item) } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.displayText)
                                        .font(DS.sans(12.5))
                                        .foregroundStyle(DS.ink)
                                        .lineSpacing(3)
                                        .lineLimit(2)
                                    Text("\(item.ageText) ago")
                                        .font(DS.mono(8))
                                        .foregroundStyle(DS.muted)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 12)
                            .padding(.leading, 14)
                            .overlay(alignment: .leading) {
                                Rectangle().fill(DS.accent).frame(width: 2)
                            }
                            .overlay(alignment: .top) {
                                Rectangle().fill(DS.rule).frame(height: 1)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        onViewAll()
                    } label: {
                        Text("VIEW ALL \(collection.count)")
                            .font(DS.mono(8.5))
                            .foregroundStyle(DS.muted)
                            .tracking(0.6)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(DS.rule, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 14)
                }
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
    }
}
