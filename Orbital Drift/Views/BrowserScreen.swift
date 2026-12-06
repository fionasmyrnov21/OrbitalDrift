import SwiftUI
import WebKit

struct BrowserScreen: View {
    static let privacyURL = URL(string: "https://orbitaldrift-gravityrunner.top/privacy-policy/")!
    let url: URL
    let manual: Bool
    let exit: () -> Void
    @EnvironmentObject private var orientation: OrientationDelegate
    @State private var status = BrowserStatus.loading
    @State private var attempt = 0

    var body: some View {
        ZStack {
            BrowserFrame(url: url, status: $status)
                .id(attempt)
                .ignoresSafeArea(.container)
            if status == .loading {
                ProgressView().padding().background(.regularMaterial, in: Capsule())
            } else if status == .failed {
                Palette.bg.ignoresSafeArea()
                VStack(spacing: 16) {
                    Text(tr("Unable to open this page"))
                    Button(tr("Retry")) {
                        status = .loading
                        attempt += 1
                    }.buttonStyle(.borderedProminent)
                    Button(tr("Open game"), action: exit)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if manual {
                Button(tr("Close"), action: exit)
                    .padding(.horizontal, 12).frame(minHeight: 44)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.horizontal, 8)
                    .accessibilityIdentifier("closePolicy")
            }
        }
        .statusBarHidden(true)
        .onAppear { orientation.setBrowserVisible(true) }
        .onDisappear { orientation.setBrowserVisible(false) }
        .preferredColorScheme(.dark)
    }
}

private enum BrowserStatus { case loading, ready, failed }

private struct BrowserFrame: UIViewRepresentable {
    let url: URL
    @Binding var status: BrowserStatus

    func makeCoordinator() -> Coordinator { Coordinator(status: $status) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = ContentSession.shared.dataStore
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        web.allowsBackForwardNavigationGestures = true
        if url == BrowserScreen.privacyURL { web.accessibilityIdentifier = url.absoluteString }
        context.coordinator.initialLoad = Task { @MainActor in
            await ContentSession.shared.prepare()
            guard !Task.isCancelled else { return }
            web.load(RequestPolicy.fresh(URLRequest(url: url)))
        }
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        coordinator.initialLoad?.cancel()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        @Binding var status: BrowserStatus
        var initialLoad: Task<Void, Never>?
        private var hasDisplayedPage = false
        init(status: Binding<BrowserStatus>) { _status = status }

        func webView(_ web: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if !hasDisplayedPage, response.isForMainFrame,
               let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
                status = .failed
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) {
            hasDisplayedPage = true
            status = .ready
        }

        func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        private func handle(_ error: Error) {
            let failure = error as NSError
            if !hasDisplayedPage && !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled) {
                status = .failed
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { status = .failed }

        func webView(_ web: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil { web.load(navigationAction.request) }
            return nil
        }
    }
}
