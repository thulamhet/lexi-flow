import SwiftUI
import UIKit

final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        let fallback = items.compactMap { $0.attributedContentText?.string }.first ?? ""
        let providers = items.flatMap { $0.attachments ?? [] }
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else {
            showLookup(fallback)
            return
        }
        provider.loadObject(ofClass: NSString.self) { [weak self] value, _ in
            let text = value as? String ?? fallback
            Task { @MainActor in self?.showLookup(text) }
        }
    }

    private func showLookup(_ text: String) {
        let host = UIHostingController(rootView: ShareLookupView(text: text) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}
