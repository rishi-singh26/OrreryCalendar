//
//  AcknowledgementsView.swift
//  Orrery
//
//  Third-party notices, opened from About: a sheet on iOS and iPadOS, its own window
//  on macOS. A grouped `Form`.
//  Keep the version, license and model credits in step with `NOTICES.md`,
//  `AstronomyEngine/LICENSE` and the website's acknowledgements page.
//
//  Accessibility: a grouped `Form` gives rounded sections on macOS too, but it reads as
//  a run of elements rather than a list of data. To make up for that, each section opens
//  with a heading (headings rotor), the model heading announces how many models follow,
//  and a "Planet models" rotor jumps straight to a planet. Each model is a separate
//  `Text`, though they all share one form row.
//

import SwiftUI

struct AcknowledgementsView: View {
#if os(macOS)
    static let windowID = "acknowledgements"
#endif

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    /// The sheet or window is outside the app's `ThemeReader`, so it applies the
    /// Appearance setting itself.
    @AppStorage(AppStorageKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system
    /// Ties the "Planet models" rotor to the model rows, including rows scrolled off screen.
    @Namespace private var modelRotorNamespace

    private static let astronomyEngineURL = URL(string: "https://github.com/cosinekitty/astronomy")!

    private struct ModelCredit: Identifiable {
        let planet: String
        /// Markdown: the model's title linked to its page, then the author and licence.
        let credit: LocalizedStringKey
        var id: String { planet }
    }

    private static let nasa = "NASA Visualization Technology Applications and Development (VTAD)"

    private static let modelCredits: [ModelCredit] = [
        ModelCredit(planet: "Mercury", credit: "[“Mercury enhanced color”](https://sketchfab.com/3d-models/mercury-enhanced-color-5931d130a5204419b3323dd41f3506b1) by kongle, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)"),
        ModelCredit(planet: "Venus", credit: "[“Venus”](https://sketchfab.com/3d-models/venus-d497ce25553447f3b7b679110c85cfa1) by Akshat, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)"),
        ModelCredit(planet: "Earth", credit: "[“Earth”](https://sketchfab.com/3d-models/earth-41fc80d85dfd480281f21b74b2de2faa) by Akshat, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)"),
        ModelCredit(planet: "Mars", credit: "[“Planet Mars - NASA Mars Landing 2021”](https://sketchfab.com/3d-models/planet-mars-nasa-mars-landing-2021-f735027736264c41b980193ee0aaf651) by Thomas Flynn, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)"),
        ModelCredit(planet: "Jupiter", credit: "[“Jupiter 3D Model”](https://science.nasa.gov/resource/jupiter-3d-model/) by \(nasa)"),
        ModelCredit(planet: "Saturn", credit: "[“Saturn 3D Model”](https://science.nasa.gov/resource/saturn-3d-model/) by \(nasa)"),
        ModelCredit(planet: "Uranus", credit: "[“Uranus 3D Model”](https://science.nasa.gov/resource/uranus-3d-model/) by \(nasa)"),
        ModelCredit(planet: "Neptune", credit: "[“Neptune”](https://sketchfab.com/3d-models/neptune-947a405a0a4348f9a49ff4bd3ed3cc4b) by Akshat, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)"),
    ]

    /// `AstronomyEngine/LICENSE`, with the hard wrapping inside each paragraph removed so it
    /// reflows to the view's width. The license requires it to ship with the app.
    private static let astronomyEngineLicense = """
        MIT License

        Copyright (c) 2019-2023 Don Cross <cosinekitty@gmail.com>

        Permission is hereby granted, free of charge, to any person obtaining a copy \
        of this software and associated documentation files (the "Software"), to deal \
        in the Software without restriction, including without limitation the rights \
        to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
        copies of the Software, and to permit persons to whom the Software is \
        furnished to do so, subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all \
        copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
        IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
        FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
        AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
        LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
        OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
        SOFTWARE.
        """

    var body: some View {
#if os(iOS)
        NavigationStack {
            BuildAcknowledgements()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        AppButton("Close", systemImage: "xmark", role: .cancel) {
                            dismiss()
                        }
                        // Esc on an iPad keyboard.
                        .keyboardShortcut(.cancelAction)
                    }
                }
        }
#else
        BuildAcknowledgements()
#endif
    }
    
    
    @ViewBuilder
    private func BuildAcknowledgements() -> some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 20) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding()
                        .background(Color.accentColor.gradient, in: .rect(cornerRadius: 20))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Acknowledgements")
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)

                        Text("Orrery is built with open-source software.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                // Built as a `String` first: an interpolation inside a `Text` literal can't be
                // a Markdown link destination.
                Text(.init("Orrery’s [source code](\(AppLinks.sourceCodeURL.absoluteString)) is released under the [MIT License](\(AppLinks.licenseURL.absoluteString)). It builds on the work below, with thanks to the people who made it."))
                    .font(.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section {
                HStack(alignment: .firstTextBaseline) {
                    Text("Astronomy Engine")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)

                    Spacer()

                    AppButton("View GitHub", action: openProjectPage)
                        .font(.callout)
#if os(macOS)
                        // `.link` always draws in the system link color, ignoring the app's accent.
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        .pointerStyle(.link)
#else
                        // Keeps the tap to the link, not the whole row.
                        .buttonStyle(.borderless)
#endif
                }

                // What it does and who made it: one row, read as one VoiceOver stop.
                VStack(alignment: .leading, spacing: 8) {
                    Text("Computes planet positions and Moon phase entirely on your device.")
                    Text("By Don Cross · v2.1.19")
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)

                Text(Self.astronomyEngineLicense)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section {
                Text("3D planet models")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    // Stands in for the row count a List would announce: "8 models".
                    .accessibilityValue(Text("^[\(Self.modelCredits.count) model](inflect: true)"))
                
                VStack(alignment: .leading, spacing: 8) {
                    // A separate `Text` per model, so each can be a rotor entry.
                    ForEach(Self.modelCredits) { model in
                        (Text(model.planet).bold() + Text(": ") + Text(model.credit))
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityRotorEntry(id: model.id, in: modelRotorNamespace)
                    }
                }
                
                Text("NASA material is used under the [NASA media guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/). Its use does not mean that NASA endorses Orrery.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .accessibilityRotor("Planet models") {
            ForEach(Self.modelCredits) { model in
                AccessibilityRotorEntry(Text(model.planet), id: model.id, in: modelRotorNamespace)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .fontDesign(.rounded)
        .preferredColorScheme(appearanceMode.colorScheme)
#if os(macOS)
        .frame(minWidth: 380, idealWidth: 380, minHeight: 460, idealHeight: 500)
        // The window has no Close button, so Esc needs its own.
        .background {
            Button("Close") { dismiss() }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .accessibilityHidden(true)
        }
#endif
    }


    private func openProjectPage() {
        openURL(Self.astronomyEngineURL) { accepted in
            if !accepted {
                InAppNotificationManager.shared.showToast(
                    title: "Couldn't open the link.",
                    type: .error
                )
            }
        }
    }
}

#Preview {
    AcknowledgementsView()
}
