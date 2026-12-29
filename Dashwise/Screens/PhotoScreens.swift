import DashwiseKit
import PhotosUI
import SwiftUI

extension AppModel {
    /// Reads a photo and opens what was found.
    func read(_ image: UIImage) async {
        let g = guide
        let r = await PhotoReader.read(image, only: library.drawings(for: g))
        photo = PhotoSession(image: image, matches: library.matches(r.reading, guide: g), messages: MessageFinder(g).read(r.words), problem: r.reading.problem)
        guard let id = photo?.id else { return }
        if case .results = paths[tab]?.last { swap(.results(id)) } else { open(.results(id)) }
    }
}

struct CameraScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var camera = Camera()
    @State private var item: PhotosPickerItem?
    @State private var working: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            Look.dash.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: { Glyph(.close, size: 24, color: .white).frame(width: 44, height: 44, alignment: .leading).contentShape(.rect) }.accessibilityLabel("Close").accessibilityIdentifier("close")
                    Spacer()
                    if camera.hasTorch, working == nil { Button { camera.torch.toggle() } label: { Glyph(.flash, size: 24, color: camera.torch ? Look.dash : .white).padding(8).background(camera.torch ? .white : .clear, in: .circle) }.accessibilityLabel(camera.torch ? "Turn the flashlight off" : "Turn the flashlight on") }
                }
                .buttonStyle(Quiet()).padding(.horizontal, Look.side)
                VStack(alignment: .leading, spacing: 6) {
                    Text(working == nil ? "Park first, then take the photo" : "Reading your dash").headline(27)
                    Text(working == nil ? "Fit the whole dash in the picture, with the lights on." : "This happens on your phone. The photo isn\u{2019}t sent anywhere.").type(16).foregroundStyle(Look.dim)
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 8).padding(.bottom, 16)
                finder
                Spacer(minLength: 0)
                controls
            }
        }
        .task { if Launch.isStill, Launch.picture != nil { return }; await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task { if let d = try? await new.loadTransferable(type: Data.self), let i = UIImage(data: d) { use(i) } else { failed = true } }
        }
    }

    private var finder: some View {
        ZStack {
            Look.panel
            if let working { Color.clear.overlay { Image(uiImage: working).resizable().scaledToFill() } }
            else { preview }
            if working == nil, camera.status == .ready || Launch.picture != nil { Frame().stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round)).padding(18) }
            if working != nil { Sweep() }
        }
        .frame(maxWidth: .infinity).aspectRatio(0.92, contentMode: .fit).clipped()
    }
    @ViewBuilder private var preview: some View {
        #if DEBUG
        if let p = Launch.picture, let i = Opener.demo(p) { Color.clear.overlay { Image(uiImage: i).resizable().scaledToFill() } } else { live }
        #else
        live
        #endif
    }
    @ViewBuilder private var live: some View {
        switch camera.status {
        case .ready: CameraPreview(session: camera.engine.session)
        case .starting: EmptyView()
        case .refused: notice("The camera is turned off for Dashwise", "Turn it on in Settings, or choose a photo you already took.", hasSettings: true)
        case .missing: notice("No camera here", "Choose a photo you already took, or tap the light on the home screen.", hasSettings: false)
        }
    }
    private func notice(_ title: String, _ text: String, hasSettings: Bool) -> some View {
        VStack(spacing: 10) {
            Text(title).type(21, 700).multilineTextAlignment(.center)
            Text(text).type(16).foregroundStyle(Look.dim).multilineTextAlignment(.center)
            if hasSettings { Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(MainButton(kind: .onDark, height: 50)).frame(width: 200).padding(.top, 8) }
        }
        .foregroundStyle(.white).padding(.horizontal, 36)
    }

    @ViewBuilder private var controls: some View {
        if working == nil {
            VStack(spacing: 16) {
                if failed { Text("That photo didn\u{2019}t open. Try another one.").type(15.5).foregroundStyle(.white) }
                if camera.status == .ready || Launch.picture != nil {
                    Button { Task { await shoot() } } label: { Circle().fill(.white).frame(width: 66, height: 66).padding(6).overlay { Circle().strokeBorder(.white, lineWidth: 3) } }.buttonStyle(Quiet()).accessibilityLabel("Take the photo").accessibilityIdentifier("shutter")
                }
                PhotosPicker(selection: $item, matching: .images) { Text("Choose a photo").type(17, 640).foregroundStyle(.white).frame(minWidth: 180, minHeight: 46).contentShape(.rect) }.accessibilityIdentifier("choose-photo")
            }
            .padding(.bottom, 10)
        }
    }
    private func shoot() async {
        #if DEBUG
        if let p = Launch.picture, let i = Opener.demo(p) { use(i); return }
        #endif
        if let i = await camera.take() { use(i) } else { failed = true }
    }
    private func use(_ i: UIImage) {
        failed = false; camera.torch = false
        withAnimation { working = i }
        Task { await app.read(i); dismiss() }
    }
}

/// Four corners, like the ones that mark each light later.
private struct Frame: Shape {
    var arm: CGFloat = 34
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + arm)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + arm, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - arm, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + arm))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - arm)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - arm, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + arm, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - arm))
        return p
    }
}
private struct Sweep: View {
    @State private var isDown = false
    var body: some View {
        GeometryReader { g in Color.white.frame(height: 2).shadow(color: .white, radius: 8).offset(y: isDown ? g.size.height - 2 : 0) }
            .onAppear { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { isDown = true } }
    }
}

/// The photo, cut to where the lights are, with a numbered frame around each.
struct MarkedPhoto: View {
    let session: PhotoSession
    let order: [Int]
    var height: CGFloat = 246
    var body: some View {
        GeometryReader { g in
            let size = session.image.size, box = area, k = zoom(g.size, size, box)
            let w = size.width * k, h = size.height * k
            let x = min(0, max(g.size.width - w, g.size.width / 2 - box.midX * w)), y = min(0, max(g.size.height - h, g.size.height / 2 - box.midY * h))
            ZStack(alignment: .topLeading) {
                Image(uiImage: session.image).resizable().frame(width: w, height: h)
                ForEach(Array(order.enumerated()), id: \.element) { n, id in
                    if let b = session.matches.first(where: { $0.id == id })?.box {
                        Frame(arm: 8).stroke(.white, lineWidth: 2).frame(width: b.width * w + 12, height: b.height * h + 12)
                            .overlay(alignment: .top) { Text("\(n + 1)").font(Archivo.fixed(16, 720)).foregroundStyle(.white).shadow(color: .black, radius: 3).offset(y: -22) }
                            .offset(x: b.x * w - 6, y: b.y * h - 6)
                    }
                }
            }
            .offset(x: x, y: y)
        }
        .frame(height: height).clipped()
        .accessibilityElement().accessibilityLabel("Your photo with \(order.count) lights marked")
    }
    private var area: CGRect {
        guard let f = session.matches.first?.box else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        return session.matches.dropFirst().reduce(CGRect(x: f.x, y: f.y, width: f.width, height: f.height)) { $0.union(CGRect(x: $1.box.x, y: $1.box.y, width: $1.box.width, height: $1.box.height)) }
    }
    /// Close enough to see the lights, never so close that one is cut off.
    private func zoom(_ view: CGSize, _ image: CGSize, _ box: CGRect) -> CGFloat {
        let fill = max(view.width / image.width, view.height / image.height)
        let fit = min((view.width - 70) / (box.width * image.width), (view.height - 90) / (box.height * image.height))
        return max(fill, min(fit, fill * 2.6))
    }
}

struct ResultsScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        if let s = app.photo {
            if s.matches.isEmpty && s.messages.isEmpty && s.added.isEmpty { BlurryScreen(problem: s.problem) } else { found(s) }
        } else { NothingHere() }
    }

    private func sorted(_ s: PhotoSession) -> [PhotoMatch] {
        s.matches.sorted { a, b in
            let u = { (m: PhotoMatch) -> Urgency in s.sign(m).map { app.library.urgency(of: LitLight($0), guide: app.guide) } ?? .unsure }
            return (u(a), a.box.x) < (u(b), b.box.x)
        }
    }
    private func found(_ s: PhotoSession) -> some View {
        let list = sorted(s), open = list.filter { !s.isDone($0) }, count = list.count
        return Screen {
            HStack { Spacer(); Button("Retake") { app.cover = .camera }.buttonStyle(Quiet()).frame(minHeight: 44).accessibilityIdentifier("retake") }
        } dash: { MarkedPhoto(session: s, order: list.map(\.id), height: list.allSatisfy(\.isClear) ? 246 : 172) } page: {
            Text(count == 0 ? "We read a message" : count == 1 ? "1 light found" : "\(count) lights found. Start here.").headline(27).padding(.top, 22).padding(.bottom, 4).accessibilityIdentifier("found")
            ForEach(Array(list.enumerated()), id: \.element.id) { n, m in row(s, m, n) }
            ForEach(s.added, id: \.self) { sign in Row { app.open(app.page(for: sign)) } label: { line(sign, title: app.library.urgency(of: LitLight(sign), guide: app.guide).words, detail: app.name(sign), note: "Added by you", isBig: false) } }
            ForEach(s.messages, id: \.self) { i in Row(id: "photo-message") { app.open(.message(i)) } label: { RowLabel("\u{201C}\(app.guide.allMessages[i].text)\u{201D}", detail: "Message on your screen") } }
            Row(id: "add-missed") { app.cover = .pickLights(s.lit.map(\.sign)) } label: { RowLabel("Is another light on? Add it", detail: "A photo can miss some.") }
        } foot: {
            if open.isEmpty, s.lit.count > 0 {
                Button(s.lit.count == 1 ? "Yes, that\u{2019}s my light" : "Yes, these are my lights") { s.lit.count == 1 ? app.open(app.page(for: s.lit[0].sign)) : app.open(.together(s.lit)) }.buttonStyle(.main).accessibilityIdentifier("confirm")
            } else if !open.isEmpty {
                Text(open.count == 1 ? "Pick the light we couldn\u{2019}t read to go on." : "Pick the \(open.count) lights we couldn\u{2019}t read to go on.").type(15.5, 560).foregroundStyle(Look.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func row(_ s: PhotoSession, _ m: PhotoMatch, _ n: Int) -> some View {
        if let sign = s.sign(m) {
            let u = app.library.urgency(of: LitLight(sign), guide: app.guide)
            VStack(spacing: 0) {
                Button { app.open(app.page(for: sign)) } label: { line(sign, title: u.words, detail: "\(n + 1). \(app.name(sign))", note: (s.chosen[m.id] == nil ? "Clear match" : "You picked this") + app.flashNote(sign), isBig: n == 0) }.buttonStyle(Quiet()).accessibilityIdentifier("result-\(n)")
                Button { app.open(.pick(s.id, m.id)) } label: { Text("Not this one?").type(14.5, 560).underline().foregroundStyle(Look.soft).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading).padding(.leading, n == 0 ? 108 : 73) }.buttonStyle(Quiet()).padding(.top, -10).accessibilityIdentifier("change-\(n)")
                Rule()
            }
        } else if s.isDone(m) {
            VStack(spacing: 0) { Button { app.open(.pick(s.id, m.id)) } label: { RowLabel("\(n + 1). Left out", detail: "You said it is none of these. Tap to change.") }.buttonStyle(Quiet()); Rule() }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 15) {
                    Snippet(session: s, match: m, size: 58)
                    VStack(alignment: .leading, spacing: 4) { Text("Not sure yet").type(20, 720).tracking(-0.3); Text("\(n + 1). Which one is it?").type(16.5, 560) }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 12)
                HStack(spacing: 9) {
                    ForEach(m.signs.prefix(2), id: \.self) { sign in
                        Button { app.photo?.chosen[m.id] = .some(sign) } label: { HStack(spacing: 9) { LampTile(art: app.art(sign), color: app.color(sign), size: 52); Text(app.name(sign)).type(15, 620).multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading) }.padding(6).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Look.edge, lineWidth: 1.5) }.contentShape(.rect) }.buttonStyle(Quiet()).accessibilityIdentifier("choice-" + sign)
                    }
                    Button { app.open(.pick(s.id, m.id)) } label: { Text(m.signs.isEmpty ? "Pick it" : "Other").type(15, 620).frame(minWidth: 62, minHeight: 64).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Look.edge, lineWidth: 1.5) }.contentShape(.rect) }.buttonStyle(Quiet()).accessibilityIdentifier("choice-other")
                }
                .padding(.bottom, 14)
                Rule()
            }
        }
    }
    private func line(_ sign: String, title: String, detail: String, note: String, isBig: Bool) -> some View {
        HStack(spacing: 16) {
            LampTile(art: app.art(sign), color: app.color(sign), size: isBig ? 92 : 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).type(isBig ? 31 : 20, 720).tracking(isBig ? -0.7 : -0.3).lineLimit(2).minimumScaleFactor(0.7)
                Text(detail).type(isBig ? 18 : 16.5, 560); Text(note).type(15, 460).foregroundStyle(Look.soft)
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            Chevron(size: 15)
        }
        .foregroundStyle(Look.ink).padding(.vertical, 13).contentShape(.rect)
    }
}

/// The real piece of the photo.
private struct Snippet: View {
    let session: PhotoSession
    let match: PhotoMatch
    var size: CGFloat = 58
    @State private var piece: UIImage?
    var body: some View {
        Group { if let piece { Image(uiImage: piece).resizable().scaledToFill() } else { Look.dash } }
            .frame(width: size, height: size).clipShape(.rect(cornerRadius: size * 0.1)).accessibilityHidden(true)
            .task { piece = PhotoReader.crop(session.image, match.box) }
    }
}

struct NothingHere: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen { EmptyView() } dash: { Color.clear.frame(height: 12) } page: {
            Text("This photo is gone").headline().padding(.top, 26)
            Para("Take a new one, or tap the light on the home screen.").padding(.top, 8)
        } foot: { Button("Take a photo") { app.cover = .camera }.buttonStyle(.main) }
    }
}

/// The real light on top, the drawings below. The driver decides.
struct PickScreen: View {
    @Environment(AppModel.self) private var app
    let match: Int
    var body: some View {
        if let s = app.photo, let m = s.matches.first(where: { $0.id == match }) {
            Screen { Text("From your photo") } dash: { Snippet(session: s, match: m, size: 150).padding(.top, 8).padding(.bottom, 26) } page: {
                Text("Which one looks like yours?").headline(28).padding(.top, 22).padding(.bottom, 12)
                Rule()
                ForEach(options(m), id: \.self) { sign in
                    Row(id: "pick-" + sign) { choose(sign) } label: { RowLabel(title: app.name(sign), detail: app.library.light(sign, guide: app.guide)?.light.looks, hasChevron: false) { LampTile(art: app.art(sign), color: app.color(sign), size: 72) } }
                }
                Row(id: "pick-none") { app.photo?.chosen[match] = .some(nil); app.back() } label: { RowLabel("None of these", detail: "We leave it out. You can add the right one after.", hasChevron: false) }
            }
        } else { NothingHere() }
    }
    /// The finder's guesses, then others in the same color.
    private func options(_ m: PhotoMatch) -> [String] {
        let same = app.library.signs.map(\.id).filter { app.guide.light($0)?.color == m.color && !m.signs.contains($0) }
        return Array((m.signs + same).prefix(max(6, m.signs.count)))
    }
    private func choose(_ sign: String) { app.photo?.chosen[match] = .some(sign); app.back() }
}

struct BlurryScreen: View {
    @Environment(AppModel.self) private var app
    let problem: PhotoProblem?
    var body: some View {
        Screen { EmptyView() } dash: {
            if let i = app.photo?.image { Image(uiImage: i).resizable().scaledToFill().frame(height: 230).frame(maxWidth: .infinity).clipped() }
        } page: {
            Text(title).headline().padding(.top, 24).accessibilityIdentifier("no-lights")
            Para("That doesn\u{2019}t mean your dash is fine. If a light is on, try again or find it by hand.").padding(.top, 10).padding(.bottom, 14)
            Steps(steps: tips)
        } foot: {
            VStack(spacing: 10) {
                Button("Take another photo") { app.cover = .camera }.buttonStyle(.main).accessibilityIdentifier("again")
                Button("Find the light by hand") { app.open(.allLights) }.buttonStyle(.outlined).accessibilityIdentifier("by-hand")
            }
        }
    }
    private var title: String {
        switch problem {
        case .tooDark: "This photo is too dark"
        case .tooBright: "This photo is too bright"
        case .tooBlurry: "This photo is too blurry"
        default: "We can\u{2019}t see a light in this photo"
        }
    }
    private var tips: [String] {
        switch problem {
        case .tooBright: ["Block the sun with your hand", "Tilt the phone to lose the glare", "Keep the car switched on"]
        default: ["Hold the phone with both hands", "Get close enough to fill the frame", "Keep the car switched on"]
        }
    }
}
