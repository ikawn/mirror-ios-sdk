import MirrorSDK
import SwiftUI
import AVKit

@main
struct MirrorWardrobeApp: App {
    var body: some Scene {
        WindowGroup { Wardrobe(session: .demo()) }
    }
}

struct Look: Identifiable {
    let id: String
    let title: String
    let shade: String
    var image: Image {
        guard let file = Bundle.main.path(forResource: id, ofType: "jpg"),
              let photo = UIImage(contentsOfFile: file) else { return Image(systemName: "tshirt") }
        return Image(uiImage: photo)
    }

    static let collection = [
        Look(id: "Oxford", title: "Oxford shirt", shade: "Sky blue"),
        Look(id: "Denim", title: "Denim jacket", shade: "Deep indigo"),
        Look(id: "Linen", title: "Linen blazer", shade: "Sand"),
        Look(id: "Rose", title: "Ribbed tee", shade: "Dusty rose")
    ]
}

// Catalogue IDs belong to the app. Only the selected reference image goes to the session.
@MainActor final class Fitting: ObservableObject {
    let client: MirrorClient?
    let catalogue: [UUID]
    let simulation: Bool
    @Published var index = 0
    @Published private(set) var state: MirrorState = .idle
    @Published private(set) var updating = false
    @Published var error: String?
    private var change: Task<Void, Never>?
    init(client: MirrorClient? = nil, catalogue: [UUID] = [], simulation: Bool = false) {
        self.client = client
        self.catalogue = catalogue
        self.simulation = simulation
        client?.onState = { [weak self] state in
            self?.state = state
            if case let .failed(reason) = state { self?.error = reason.message }
        }
    }

    static let products = Look.collection.map { _ in UUID() }
    static func image(for product: UUID) throws -> Data {
        guard let i = products.firstIndex(of: product),
              let url = Bundle.main.url(forResource: Look.collection[i].id, withExtension: "jpg")
        else { throw MirrorError.invalidGarment }
        return try Data(contentsOf: url)
    }

    // Supply your own authenticated backend call here. Every Start asks for a fresh session.
    static func platform(sessionProvider: @escaping MirrorSessionProvider) -> Fitting {
        let client = MirrorClient(sessionProvider: sessionProvider, referenceImage: { try image(for: $0) })
        return Fitting(client: client, catalogue: products)
    }

    static func demo() -> Fitting {
        return Fitting()
    }
    var busy: Bool {
        switch state {
        case .idle, .failed, .ended: false
        default: true
        }
    }
    var caption: String {
        switch state {
        case .live: updating ? "Changing look…" : simulation ? "Synthetic video" : "Live"
        case .ending: "Confirming end…"
        case .queued: "Waiting for a session…"
        default: "Preparing try-on…"
        }
    }
    func start() {
        guard !busy, let client, catalogue.indices.contains(index) else { return }
        do { try client.start(configuration: .init(model: .standard), catalogueItem: catalogue[index]) }
        catch { self.error = (error as? MirrorError)?.message ?? "Couldn’t start. Try again." }
    }
    func select(_ next: Int) {
        guard next != index, !updating else { return }
        guard busy else { index = next; return }
        guard let client, state == .live, catalogue.indices.contains(next) else { return }
        updating = true
        change = Task {
            defer { updating = false }
            do {
                try await client.changeGarment(to: catalogue[next])
                if !Task.isCancelled && state == .live { index = next }
            } catch is CancellationError {} catch {
                if !Task.isCancelled { self.error = "Couldn’t switch. Try again." }
            }
        }
    }
    func stop() {
        guard busy else { return }
        change?.cancel()
        Task { await client?.stop() }
    }
}

private let berry = Color(red: 0.46, green: 0.15, blue: 0.28)

private extension View {
    @ViewBuilder func glass<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26, *) { glassEffect(.regular, in: shape) }
        else { background(.regularMaterial, in: shape) }
    }
}

struct Wardrobe: View {
    @StateObject private var fitting: Fitting
    @State private var preview = false
    @State private var replay: AVPlayer?
    private var sample: URL? {
        #if targetEnvironment(simulator)
        let file = URL.documentsDirectory.appending(path: "Oxford.mp4")
        if fitting.client == nil && FileManager.default.fileExists(atPath: file.path) { return file }
        #endif
        return nil
    }
    private func closePreview() {
        replay?.pause()
        replay = nil
        preview = false
    }
    @State private var orientation: MirrorOrientation = .portrait
    @State private var about = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    init(session: Fitting) { _fitting = StateObject(wrappedValue: session) }
    private var look: Look { Look.collection[fitting.index] }
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 680 && (geo.size.height < 540 || geo.size.width >= 800)
            let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                stage.frame(maxWidth: .infinity, maxHeight: .infinity)
                ScrollView {
                    details.padding(.horizontal, wide ? 28 : 22).padding(.vertical, 18)
                        .frame(minHeight: wide ? geo.size.height : nil)
                }
                .scrollBounceBehaviorIfAvailable()
                .frame(width: wide ? min(410, geo.size.width * 0.43) : nil,
                       height: wide ? nil : min(geo.size.height * 0.55, typeSize.isAccessibilitySize ? 420 : 310))
            }
            .onAppear { orient() }
            .onChange(of: geo.size) { _ in orient() }
        }
        .background(Color(uiColor: .systemBackground))
        .onChange(of: phase) { if $0 == .background { closePreview(); fitting.stop() } }
        .onDisappear { closePreview(); fitting.stop() }
        .sheet(isPresented: $about) {
            NavigationStack {
                List {
                    Section("Native try-on") {
                        Text("Choose a piece, then start. Tap another thumbnail to change clothes in the same session. Stop ends the session.")
                        Text(sample != nil ? "Watch the recorded Oxford try-on from the native SDK test. Connect your app’s backend for live try-on." : fitting.simulation ? "Local synthetic test. No credits used." :
                                fitting.client == nil ? "Camera preview is local. Connect your app’s backend to start a live try-on." :
                                "Standard · 720p. This test uses iKawn credits and stops automatically.")
                    }
                }
                .navigationTitle("About Mirror").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { about = false } }
            }
            .presentationDetents([.medium, .large])
        }
        .alert("Try-on", isPresented: Binding(get: { fitting.error != nil }, set: { _ in fitting.error = nil })) {
            Button("OK") { fitting.error = nil }
        } message: { Text(fitting.error ?? "") }
    }

    private func orient() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        switch scene?.interfaceOrientation {
        case .landscapeLeft: orientation = .landscapeLeft
        case .landscapeRight: orientation = .landscapeRight
        case .portraitUpsideDown: orientation = .portraitUpsideDown
        default: orientation = .portrait
        }
        fitting.client?.orient(orientation)
    }

    private var stage: some View {
        ZStack {
            if let replay {
                Color.black
                VideoPlayer(player: replay)
                    .aspectRatio(894.0 / 674, contentMode: .fit)
                    .accessibilityLabel("Recorded Oxford try-on")
            } else if preview {
                MirrorCameraPreview(orientation: orientation)
            } else if fitting.busy, let client = fitting.client {
                Color.black
                MirrorVideo(client: client)
                if fitting.state != .live { ProgressView().tint(.white) }
                VStack { Spacer(); Text(fitting.caption).font(.subheadline.bold()).padding(12).glass(Capsule()).padding() }
            } else {
                GeometryReader { geometry in
                    look.image.resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped().blur(radius: 72).opacity(0.14).accessibilityHidden(true)
                }
                look.image.resizable().scaledToFit()
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0),
                                               .init(color: .black, location: 0.045),
                                               .init(color: .black, location: 0.955),
                                               .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                    .id(look.id).transition(.opacity).accessibilityLabel(look.shade + " " + look.title)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(fitting.busy ? Color.black : Color(white: 0.925))
        .clipped()
        .overlay(alignment: .top) {
            HStack {
                HStack(spacing: 7) {
                    Text("iKawn").font(.title3.weight(.black))
                    Text("Mirror").font(.title3.weight(.medium))
                }
                .lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 16).frame(minHeight: 44).glass(Capsule())
                Spacer()
                Button { about = true } label: {
                    Image(systemName: "info.circle").font(.body.bold()).frame(width: 44, height: 44).glass(Circle())
                }
                .accessibilityLabel("About Mirror")
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 22).padding(.top, 6)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(look.title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text(look.shade).foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                ForEach(Array(Look.collection.enumerated()), id: \.element.id) { n, item in
                    if fitting.client == nil || fitting.catalogue.indices.contains(n) {
                        Button {
                            if replay != nil { closePreview() }
                            withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.2)) { fitting.select(n) }
                        } label: {
                            item.image.resizable().scaledToFit().frame(maxWidth: 64, maxHeight: 64)
                                .clipShape(.rect(cornerRadius: 13))
                                .padding(3).overlay { RoundedRectangle(cornerRadius: 16).stroke(n == fitting.index ? berry : .clear, lineWidth: 2) }
                        }
                        .accessibilityLabel(item.title).accessibilityIdentifier("choose-" + item.id)
                        .accessibilityAddTraits(n == fitting.index ? .isSelected : [])
                        .disabled(fitting.updating || (fitting.busy && fitting.state != .live))
                    }
                }
            }
            VStack(spacing: 8) {
                Button {
                    if fitting.busy { fitting.stop() }
                    else if fitting.client != nil { orient(); fitting.start() }
                    else if preview || replay != nil { closePreview() }
                    else if let sample {
                        fitting.select(0)
                        let player = AVPlayer(url: sample)
                        replay = player
                        player.play()
                    } else { orient(); preview = true }
                } label: {
                    let title = fitting.busy || preview || replay != nil ? "Stop" : sample != nil ? "Replay Oxford try-on" : fitting.simulation ? "Test synthetic stream" : fitting.client == nil ? "Preview camera" : "Start try-on"
                    Label(title, systemImage: fitting.busy || preview || replay != nil ? "stop.fill" : sample != nil ? "play.fill" : "video.fill")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .mirrorButton()
                .accessibilityIdentifier("action")
                Text(sample != nil ? "Recorded SDK test · No credits used" : fitting.simulation ? "Simulator only · No credits used" :
                        fitting.client == nil ? "Local preview · Connect your backend for live try-on." : "Standard · 720p · Uses iKawn credits")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
    }
}

private extension View {
    @ViewBuilder func mirrorButton() -> some View {
        if #available(iOS 26, *) { buttonStyle(.glassProminent).tint(berry).controlSize(.large) }
        else { buttonStyle(.borderedProminent).tint(berry).buttonBorderShape(.capsule).controlSize(.large) }
    }
    @ViewBuilder func scrollBounceBehaviorIfAvailable() -> some View {
        if #available(iOS 16.4, *) { scrollBounceBehavior(.basedOnSize) }
        else { self }
    }
}
