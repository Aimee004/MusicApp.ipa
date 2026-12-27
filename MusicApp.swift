import SwiftUI
import AVFoundation
import MediaPlayer
import YouTubeKit

@MainActor
final class Player: ObservableObject {
    @Published var status = "Dán link rồi bấm Phát"
    @Published var playing = false
    private let player = AVPlayer()

    init() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.set(true) }; return .success }
        c.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.set(false) }; return .success }
    }

    func load(_ link: String) async {
        status = "Đang tải..."
        do {
            guard let url = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                status = "Link không hợp lệ"; return
            }
            // .remote: dự phòng qua máy chủ của thư viện khi tách trên máy bị lỗi
            let video = YouTube(url: url, methods: [.local, .remote])
            let streams = try await video.streams
            guard let audio = streams.filterAudioOnly()
                .filter({ $0.fileExtension == .m4a })
                .highestAudioBitrateStream() else {
                status = "Không tìm thấy âm thanh cho link này"; return
            }
            let title = (try? await video.metadata)?.title ?? "YouTube"
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player.replaceCurrentItem(with: AVPlayerItem(url: audio.url))
            status = title
            MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: title]
            set(true)
        } catch {
            status = "Lỗi: \(error.localizedDescription)"
        }
    }

    func set(_ on: Bool) {
        if on { player.play() } else { player.pause() }
        playing = on
    }
}

struct ContentView: View {
    @StateObject private var p = Player()
    @State private var link = ""

    var body: some View {
        VStack(spacing: 20) {
            TextField("Link YouTube", text: $link)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Phát") { Task { await p.load(link) } }
                .buttonStyle(.borderedProminent)
            Text(p.status).multilineTextAlignment(.center)
            Button(p.playing ? "Tạm dừng" : "Tiếp tục") { p.set(!p.playing) }
        }
        .padding()
    }
}

@main
struct MusicApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
