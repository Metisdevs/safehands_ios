import SwiftUI
import WebKit
import Network
import UIKit
import Combine

private enum SafeHandsConfiguration {
    static let startURL = URL(string: "https://main.dc4k0gwwrmmjf.amplifyapp.com/driver-app")!
    static let host = startURL.host!
}

struct ContentView: View {
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var isOffline = false
    @State private var progress = 0.0
    @State private var reloadToken = UUID()
    @StateObject private var network = NetworkMonitor()

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground).ignoresSafeArea()
            DriverWebView(
                reloadToken: reloadToken,
                onProgress: { value in
                    progress = value
                    if value >= 1 { isLoading = false }
                },
                onNavigationStart: {
                    isLoading = true
                    loadFailed = false
                },
                onNavigationFailure: {
                    isLoading = false
                    loadFailed = true
                }
            )
            .ignoresSafeArea(edges: .bottom)
            .accessibilityLabel("Safe Hands Driver")

            if isLoading && !loadFailed {
                VStack(spacing: 18) {
                    Image(systemName: "hands.sparkles.fill")
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(Color(red: 0.18, green: 0.47, blue: 0.59))
                    Text("Safe Hands")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    ProgressView(value: progress)
                        .tint(Color(red: 0.18, green: 0.47, blue: 0.59))
                        .frame(maxWidth: 210)
                    Text("Loading your driver workspace…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(30)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                .accessibilityElement(children: .combine)
            }

            if loadFailed || isOffline {
                VStack(spacing: 14) {
                    Image(systemName: isOffline ? "wifi.slash" : "arrow.clockwise.icloud")
                        .font(.system(size: 38))
                        .foregroundStyle(Color(red: 0.18, green: 0.47, blue: 0.59))
                    Text(isOffline ? "You’re offline" : "Couldn’t load Safe Hands")
                        .font(.title3.bold())
                    Text(isOffline
                         ? "Reconnect to the internet to use your driver workspace."
                         : "Check your connection and try loading the driver workspace again.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") { retry() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.18, green: 0.47, blue: 0.59))
                        .padding(.top, 4)
                }
                .padding(28)
                .frame(maxWidth: 340)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                .accessibilityElement(children: .contain)
            }
        }
        .onChange(of: network.isConnected) { connected in
            isOffline = !connected
            if connected && loadFailed { retry() }
        }
        .preferredColorScheme(.light)
    }

    private func retry() {
        guard network.isConnected else {
            isOffline = true
            return
        }
        isOffline = false
        loadFailed = false
        isLoading = true
        progress = 0
        reloadToken = UUID()
    }
}

private struct DriverWebView: UIViewRepresentable {
    let reloadToken: UUID
    let onProgress: (Double) -> Void
    let onNavigationStart: () -> Void
    let onNavigationFailure: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.lastReloadToken = reloadToken
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        webView.addObserver(context.coordinator, forKeyPath: #keyPath(WKWebView.estimatedProgress), options: .new, context: nil)
        context.coordinator.webView = webView
        context.coordinator.loadStartPage()
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.lastReloadToken != reloadToken else { return }
        context.coordinator.lastReloadToken = reloadToken
        context.coordinator.loadStartPage()
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.removeObserver(coordinator, forKeyPath: #keyPath(WKWebView.estimatedProgress))
        webView.navigationDelegate = nil
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: DriverWebView
        weak var webView: WKWebView?
        var lastReloadToken = UUID()

        init(_ parent: DriverWebView) { self.parent = parent }

        func loadStartPage() {
            guard let webView else { return }
            parent.onNavigationStart()
            webView.load(URLRequest(url: SafeHandsConfiguration.startURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
        }

        override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
            guard keyPath == #keyPath(WKWebView.estimatedProgress),
                  let webView = object as? WKWebView else {
                super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
                return
            }
            DispatchQueue.main.async { self.parent.onProgress(webView.estimatedProgress) }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.onNavigationStart()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onProgress(1)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.onNavigationFailure()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.onNavigationFailure()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            if url.scheme == "https", url.host == SafeHandsConfiguration.host {
                decisionHandler(.allow)
            } else if navigationAction.navigationType == .linkActivated, UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            } else if url.scheme == "mailto" || url.scheme == "tel" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.cancel)
            }
        }
    }
}

@MainActor
private final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected = true
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "SafeHands.NetworkMonitor")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in self?.isConnected = path.status == .satisfied }
        }
        monitor.start(queue: queue)
    }

    deinit { monitor.cancel() }
}

#Preview {
    ContentView()
}
