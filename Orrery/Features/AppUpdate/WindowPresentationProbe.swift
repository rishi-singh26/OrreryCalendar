//
//  WindowPresentationProbe.swift
//  Orrery
//
//  Tells whether the window hosting a view is already presenting something. SwiftUI would
//  replace an open sheet with one presented from the root, so the update prompt waits.
//

import SwiftUI

@MainActor
final class WindowPresentationProbe {
#if os(iOS)
    fileprivate weak var view: UIView?
    
    /// Sheets, popovers, alerts and the share sheet.
    var isPresenting: Bool {
        view?.window?.rootViewController?.presentedViewController != nil
    }
#else
    fileprivate weak var view: NSView?
    
    /// Sheets and popovers. A popover is a child window of its own class.
    var isPresenting: Bool {
        guard let window = view?.window else { return false }
        return window.attachedSheet != nil
            || (window.childWindows ?? []).contains { $0.className.contains("Popover") }
    }
#endif
}

#if os(iOS)
struct WindowPresentationProbeView: UIViewRepresentable {
    let probe: WindowPresentationProbe
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        probe.view = view
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {}
}
#else
struct WindowPresentationProbeView: NSViewRepresentable {
    let probe: WindowPresentationProbe
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        probe.view = view
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}
#endif
