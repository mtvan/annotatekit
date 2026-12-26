// `.annotatable()` — optional exact source mapping. While annotate mode is on, each tagged view
// reports its screen frame and its `#filePath`/`#line` to an in-process registry; a pin on (or
// inside) that view then carries the file and line. While it's off, tagged views do no geometry
// work at all (one observed Bool), and outside DEBUG the modifier returns `self`.
// Occlusion: views under a sheet or cover go on reporting their frames, so each registration also
// holds an empty UIView, which tells whether it's in the front screen's hierarchy.
// Public: View.annotatable(_:file:line:)

#if canImport(SwiftUI)
import SwiftUI
#endif
#if DEBUG && canImport(UIKit)
#if canImport(AnnotateCore) // the CocoaPods build compiles AnnotateCore into this module
import AnnotateCore
#endif
import Observation
import UIKit
#endif

#if canImport(SwiftUI)
extension View {
    /// Tags this view for annotation source mapping.
    /// - Parameter name: shown on pins and in the prompt; defaults to the file name.
    public func annotatable(_ name: String? = nil, file: String = #filePath, line: Int = #line) -> some View {
        #if DEBUG && canImport(UIKit)
        modifier(AnnotatableModifier(name: name, file: file, line: line))
        #else
        self
        #endif
    }
}
#endif

#if DEBUG && canImport(UIKit)
/// Live `.annotatable()` registrations. Only `isCollecting` is observed (it switches frame
/// tracking on in every tagged view); the registrations themselves are read on tap.
@MainActor
@Observable
final class AnnotatableRegistry {
    static let shared = AnnotatableRegistry()

    private(set) var isCollecting = false
    @ObservationIgnored private var views: [UUID: (view: RegisteredView, marker: UIView)] = [:]

    func setCollecting(_ collecting: Bool) {
        guard collecting != isCollecting else { return }
        isCollecting = collecting
        if !collecting { views.removeAll() }
    }

    func update(_ token: UUID, view: RegisteredView, marker: UIView) {
        views[token] = (view, marker)
    }

    func remove(_ token: UUID) {
        views[token] = nil
    }

    /// Registrations that are at least partly on screen and inside `front`, the topmost screen at the
    /// pin (`ElementScanner.frontScreen`). Without that, a small view under a sheet would win over the
    /// sheet's own, larger one.
    func visible(in bounds: CGRect, front: UIView?) -> [RegisteredView] {
        guard let front else { return [] }
        return views.values
            .filter { $0.view.frame.clipped(to: bounds).area > 0 && $0.marker.isDescendant(of: front) }
            .map(\.view)
    }
}

private struct AnnotatableModifier: ViewModifier {
    let name: String?
    let file: String
    let line: Int
    @State private var token = UUID()
    @State private var marker = MarkerHolder()

    func body(content: Content) -> some View {
        content.background {
            if AnnotatableRegistry.shared.isCollecting {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { register(proxy.frame(in: .global)) }
                        .onChange(of: proxy.frame(in: .global)) { _, frame in register(frame) }
                        .onDisappear { AnnotatableRegistry.shared.remove(token) }
                        // No size: it's only there to be found in the view hierarchy
                        .background { Marker(view: marker.view).frame(width: 0, height: 0) }
                }
            }
        }
    }

    private func register(_ frame: CGRect) {
        AnnotatableRegistry.shared.update(
            token,
            view: RegisteredView(name: name, frame: frame, file: file, line: line),
            marker: marker.view
        )
    }
}

/// Keeps one marker per tagged view, made only once annotate mode first needs it.
@MainActor
private final class MarkerHolder {
    lazy var view: UIView = {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }()
}

private struct Marker: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView { view }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
