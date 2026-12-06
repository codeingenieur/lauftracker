import MapKit
import SwiftData
import SwiftUI
import UIKit

struct RecordView: View {
    @Environment(RunTracker.self) private var tracker
    @Environment(\.modelContext) private var context
    @Environment(HealthStore.self) private var health
    @AppStorage("voiceOff") private var voiceOff = false
    @AppStorage("targetSeconds") private var targetSeconds = 6900.0  // 1:55:00

    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var confirmStop = false
    @State private var savedRun: Run?
    @State private var tooShort = false

    private var targetPace: Double { targetSeconds / 21.0975 }

    private var avgPace: Double? {
        tracker.distance > 50 ? tracker.elapsed / (tracker.distance / 1000) : nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                map
                panel
            }
            .navigationTitle("Laufen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        voiceOff.toggle()
                    } label: {
                        Image(systemName: voiceOff ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    }
                    .accessibilityLabel(voiceOff ? "Sprachansage aus" : "Sprachansage an")
                }
            }
        }
        .task {
            tracker.prepare()
            while !Task.isCancelled {
                tracker.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .sensoryFeedback(.start, trigger: tracker.phase)
        .sensoryFeedback(.success, trigger: tracker.splits.count)
        .confirmationDialog("Lauf beenden?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Speichern") { save() }
            Button("Verwerfen", role: .destructive) { tracker.discard() }
            Button("Weiterlaufen", role: .cancel) {}
        }
        .sheet(item: $savedRun) { run in
            NavigationStack {
                RunDetailView(run: run)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fertig") { savedRun = nil }
                        }
                    }
            }
        }
        .alert("Lauf zu kurz", isPresented: $tooShort) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Unter 50 m wird nichts gespeichert.")
        }
    }

    // MARK: Map

    private var map: some View {
        let segs = segments(of: tracker.points)
        return Map(position: $camera) {
            UserAnnotation()
            ForEach(segs.indices, id: \.self) { i in
                MapPolyline(coordinates: segs[i])
                    .stroke(.orange, lineWidth: 5)
            }
        }
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: Display

    private var panel: some View {
        VStack(spacing: 16) {
            if !tracker.isAuthorized && tracker.authorization != .notDetermined {
                permissionHint
            }

            Text(Fmt.duration(tracker.elapsed))
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tracker.phase == .paused ? .secondary : .primary)

            HStack {
                metric("Kilometer", Fmt.km(tracker.distance))
                metric("Pace", Fmt.pace(tracker.currentPace))
                metric("Ø Pace", Fmt.pace(avgPace))
            }

            if tracker.phase == .idle {
                gpsStatus
            } else {
                Text("Ziel-Pace \(Fmt.pace(targetPace)) /km")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            controls
        }
        .padding()
        .background(.regularMaterial)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var gpsStatus: some View {
        let acc = tracker.accuracy ?? -1
        let good = acc >= 0 && acc <= 15
        let text = acc >= 0 ? "GPS ±\(Int(acc)) m" : "GPS sucht …"
        return Label(text, systemImage: good ? "location.fill" : "location")
            .font(.subheadline)
            .foregroundStyle(good ? .green : .orange)
    }

    private var permissionHint: some View {
        VStack(spacing: 8) {
            Text("Ohne Standortzugriff kann die App keine Strecke aufzeichnen.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
            Button("Einstellungen öffnen") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch tracker.phase {
        case .idle:
            Button {
                tracker.start()
            } label: {
                Text("Start").bigButton(.orange)
            }
            .disabled(!tracker.isAuthorized)
        case .running:
            HStack(spacing: 12) {
                Button {
                    tracker.pause()
                } label: {
                    Text("Pause").bigButton(.gray)
                }
                Button {
                    confirmStop = true
                } label: {
                    Text("Stopp").bigButton(.red)
                }
            }
        case .paused:
            HStack(spacing: 12) {
                Button {
                    tracker.resume()
                } label: {
                    Text("Weiter").bigButton(.green)
                }
                Button {
                    confirmStop = true
                } label: {
                    Text("Stopp").bigButton(.red)
                }
            }
        }
    }

    private func save() {
        if let run = tracker.finish() {
            context.insert(run)
            try? context.save()
            savedRun = run
            Task { await health.syncRuns([run], context: context) }
        } else {
            tooShort = true
        }
    }
}

extension View {
    func bigButton(_ color: Color) -> some View {
        self
            .font(.title3.bold())
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(color, in: RoundedRectangle(cornerRadius: 16))
    }
}
