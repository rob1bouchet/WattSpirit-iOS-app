//
//  ConsumptionHeatmapView.swift
//  WattSpiritiOS
//

import SwiftUI

struct ConsumptionHeatmapView: View {
    let model: HeatmapModel

    private let cellSpacing: CGFloat = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ForEach(model.columnLabels, id: \.self) { label in
                    Text(label)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            ForEach(Array(model.rowLabels.enumerated()), id: \.offset) { rowIndex, rowLabel in
                HStack(spacing: 8) {
                    Text(rowLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)

                    HStack(spacing: cellSpacing) {
                        ForEach(0..<model.columnLabels.count, id: \.self) { column in
                            let cell = model.cells.first { $0.row == rowIndex && $0.column == column }
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(cellColor(cell?.normalizedIntensity ?? 0))
                                .frame(height: 18)
                                .accessibilityLabel(cell?.accessibilityLabel ?? "Empty")
                        }
                    }
                }
            }

            Text(model.caption)
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
    }

    private func cellColor(_ intensity: Double) -> Color {
        Color.primary.opacity(0.06 + intensity * 0.55)
    }
}