// Spina: colore e piccoli pezzi visivi. Forme, riempimenti, tipi e movimenti vengono da Sguardo (Vendor/Sguardo).

import AppKit
import SwiftUI

extension SG.Accent {
    /// Ambra, come una birra alla spina. Il bianco sopra arriva a circa 2,6:1 di contrasto: per i pulsanti va bene
    /// con testo semibold, non per testo lungo.
    static let spina = SG.Accent(hex: 0xE38A12)
}

/// Icona di un'app installata, o un simbolo dentro una piastrella quando non c'è.
struct ItemIcon: View {
    let item: Item

    var body: some View {
        Group {
            if case .app = item.kind, let url = item.location, item.isInstalled {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .interpolation(.high)
            } else {
                RoundedRectangle.sgTile
                    .fill(SG.Fill.neutralButton)
                    .overlay(
                        Image(systemName: item.kind == .llama ? "cpu" : "shippingbox")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(SG.Ink.secondary)
                    )
                    .padding(3)
            }
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }
}
