import KopfkapitalCore
import SwiftUI

// Was ist neu? Vollbild nach einem Update und aus dem Profil.

struct NewsView: View {
    @EnvironmentObject var store: Store
    let releases: [News.Release]
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    ForEach(releases.indices, id: \.self) { k in
                        if k > 0 { older(releases[k]) }
                        ForEach(releases[k].items.indices, id: \.self) { i in
                            NewsRow(item: releases[k].items[i])
                                .entrance(shown, index: k == 0 ? i + 1 : 6)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 20)
            }
            Button(tr("Alles klar")) { store.closeNews() }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .background(K.bg.ignoresSafeArea())
        .onAppear { shown = true }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Taler(mood: .cheer, size: 116)
                .accessibilityHidden(true)
            Text(tr("Das ist neu"))
                .font(rounded(34, .heavy))
                .foregroundColor(K.ink)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            if let r = releases.first {
                Text(about(r)).font(rounded(14, .semibold)).foregroundColor(K.ink2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8)
        .entrance(shown)
    }

    /// Überschrift einer früheren Version
    private func older(_ r: News.Release) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            K.line.frame(height: 1)
            Text(about(r))
                .font(rounded(15))
                .foregroundColor(K.ink2)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, 10)
        .entrance(shown, index: 6)
    }

    private func about(_ r: News.Release) -> String { tr("Version %a · %b", r.version, Day.long(r.date)) }
}

private struct NewsRow: View {
    let item: News.Item

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: sf(item.icon))
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(rounded(17)).foregroundColor(K.ink)
                Text(item.text).font(.system(size: 15)).foregroundColor(K.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        switch item.tint {
        case .pri: return K.pri
        case .gold: return K.gold
        case .ok: return K.ok
        case .flame: return K.flame
        case .bad: return K.bad
        }
    }
}
