import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var ar: ARModel
    @EnvironmentObject var web: WebHost
    @Environment(\.scenePhase) private var scenePhase
    @State private var showWeb = false
    @State private var urlText = UserDefaults.standard.string(forKey: "lastURL") ?? "http://"
    @State private var urlError: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if showWeb {
                WebScreen(host: web).ignoresSafeArea()
                webOverlay
            } else {
                RoomSceneView(room: ar.room).ignoresSafeArea()
                arScreen
                if let problem = ar.problem { problemCard(problem) }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            ar.startIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { ar.startIfNeeded() }
        }
    }

    // MARK: screen 1

    private var arScreen: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tracking: \(ar.stateText)").foregroundColor(ar.stateColor)
                Text("Reason: \(ar.reasonText)")
                Text(String(format: "x %.2f  y %.2f  z %.2f m", ar.position.x, ar.position.y, ar.position.z))
                Text(String(format: "From start: %.2f m", ar.distance))
                Text("\(ar.fps) fps   \(ar.formatText)")
                Text(ar.markText)
                Text("Floor grid is assumed 1.3 m below the start.").font(.system(size: 11)).foregroundColor(.gray)
            }
            .font(.system(size: 20, weight: .bold, design: .monospaced))
            .foregroundColor(.white)
            .padding(10)
            .background(Color.black.opacity(0.55))
            .cornerRadius(10)

            Spacer()

            HStack(spacing: 10) {
                Button(action: { ar.mark() }) {
                    Text("Mark").font(.title2.bold()).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                Button(action: { ar.run(reset: true) }) {
                    Text("Reset").font(.title3).padding(.vertical, 14).padding(.horizontal, 12)
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 8) {
                TextField("http://192.168.x.x:5173/", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .submitLabel(.go)
                    .onSubmit { open() }
                Button("Open") { open() }.buttonStyle(.borderedProminent)
                if web.currentURL != nil {
                    Button("Page") { setWeb(true) }.buttonStyle(.bordered)
                }
            }
            if let urlError { Text(urlError).foregroundColor(.red).font(.footnote) }
        }
        .padding(10)
    }

    private func open() {
        guard let url = WebHost.parse(urlText) else {
            urlError = "That is not a valid http:// or https:// address."
            return
        }
        urlError = nil
        urlText = url.absoluteString
        UserDefaults.standard.set(urlText, forKey: "lastURL")
        web.load(url)
        setWeb(true)
    }

    private func setWeb(_ on: Bool) {
        showWeb = on
        web.visible = on
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func problemCard(_ text: String) -> some View {
        VStack(spacing: 12) {
            Text(text).multilineTextAlignment(.center)
            HStack {
                if ar.problemNeedsSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }.buttonStyle(.borderedProminent)
                }
                Button("Try again") { ar.startIfNeeded() }.buttonStyle(.bordered)
            }
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .cornerRadius(14)
        .padding(24)
    }

    // MARK: screen 2

    private var webOverlay: some View {
        ZStack {
            VStack {
                HStack(spacing: 8) {
                    Button(action: { setWeb(false) }) {
                        Image(systemName: "chevron.backward.circle.fill").font(.system(size: 34))
                    }
                    Text("\(ar.stateText) \(ar.fps) fps")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(ar.stateColor)
                        .padding(4)
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(6)
                    Spacer()
                }
                .padding(.leading, 8)
                Spacer()
            }
            if web.loading && web.loadError == nil { ProgressView().scaleEffect(1.5) }
            if let error = web.loadError {
                VStack(spacing: 12) {
                    Text("The page did not load").font(.headline)
                    Text(error).font(.footnote).multilineTextAlignment(.center)
                    Text(web.currentURL?.absoluteString ?? "").font(.footnote).foregroundColor(.gray)
                    HStack {
                        Button("Retry") { web.retry() }.buttonStyle(.borderedProminent)
                        Button("Back") { setWeb(false) }.buttonStyle(.bordered)
                    }
                }
                .padding(16)
                .background(.ultraThinMaterial)
                .cornerRadius(14)
                .padding(24)
            }
        }
    }
}
