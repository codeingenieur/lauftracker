import SwiftUI
import SwiftData
import MapKit

struct HistoryView: View {
    @Query(sort: \Run.date, order: .reverse) private var runs: [Run]
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            List {
                ForEach(runs) { run in
                    NavigationLink {
                        RunDetailView(run: run)
                    } label: {
                        RunRow(run: run)
                    }
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(runs[i]) }
                }
            }
            .overlay {
                if runs.isEmpty {
                    ContentUnavailableView("Noch keine Läufe",
                                           systemImage: "figure.run",
                                           description: Text("Starte deinen ersten Lauf im Tab „Laufen“."))
                }
            }
            .navigationTitle("Verlauf")
        }
    }
}

struct RunRow: View {
    let run: Run

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Fmt.km(run.distance)) km")
                    .font(.headline)
                Text(run.date.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.duration(run.duration))
                    .monospacedDigit()
                Text("\(Fmt.pace(run.pace)) /km")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}

struct RunDetailView: View {
    let run: Run

    var body: some View {
        let segs = segments(of: run.route)
        let fastest = run.splits.min() ?? 1

        List {
            if !segs.isEmpty {
                Section {
                    Map(initialPosition: .automatic) {
                        ForEach(segs.indices, id: \.self) { i in
                            MapPolyline(coordinates: segs[i])
                                .stroke(.orange, lineWidth: 4)
                        }
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section("Übersicht") {
                LabeledContent("Distanz", value: "\(Fmt.km(run.distance)) km")
                LabeledContent("Zeit", value: Fmt.duration(run.duration))
                LabeledContent("Ø Pace", value: "\(Fmt.pace(run.pace)) /km")
            }

            if !run.splits.isEmpty {
                Section("Kilometer") {
                    ForEach(run.splits.indices, id: \.self) { i in
                        let s = run.splits[i]
                        HStack(spacing: 10) {
                            Text("km \(i + 1)")
                                .frame(width: 52, alignment: .leading)
                                .foregroundStyle(.secondary)
                            Capsule()
                                .fill(s == fastest ? Color.orange : Color.orange.opacity(0.45))
                                .frame(width: max(12, 140 * fastest / s), height: 10)
                            Spacer()
                            Text(Fmt.pace(s))
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .navigationTitle(run.date.formatted(date: .abbreviated, time: .shortened))
        .navigationBarTitleDisplayMode(.inline)
    }
}
