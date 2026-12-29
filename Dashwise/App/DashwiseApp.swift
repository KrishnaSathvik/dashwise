import DashwiseKit
import SwiftUI
import UIKit

@main
struct DashwiseApp: App {
    @State private var app: AppModel

    init() {
        #if DEBUG
        if Launch.resets { UserDefaults.standard.set(Launch.isExample || Launch.open != nil, forKey: "hasStarted") }
        #endif
        _app = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                // The top of every screen is a dark dash, so the clock and battery stay white.
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @AppStorage("hasStarted") private var hasStarted = false
    @State private var opened: Set<AppTab> = [.home]

    var body: some View {
        @Bindable var app = app
        Group {
            if hasStarted { tabs } else { AddCarFlow(isFirst: true) { hasStarted = true } }
        }
        .background(Look.dash.ignoresSafeArea())
        .fullScreenCover(item: $app.cover) { CoverView(cover: $0) }
        .task { Opener.run(app) }
    }

    private var tabs: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    if opened.contains(tab) || app.tab == tab {
                        NavigationStack(path: Binding(get: { app.paths[tab] ?? [] }, set: { app.paths[tab] = $0 })) {
                            home(tab)
                                .toolbar(.hidden, for: .navigationBar)
                                .navigationDestination(for: Page.self) { PageView(page: $0) }
                        }
                        .opacity(app.tab == tab ? 1 : 0)
                        .allowsHitTesting(app.tab == tab)
                        .accessibilityHidden(app.tab != tab)
                    }
                }
            }
            if (app.paths[app.tab] ?? []).isEmpty { TabStrip() }
        }
        .ignoresSafeArea(.keyboard, edges: (app.paths[app.tab] ?? []).isEmpty ? .bottom : [])
        .onChange(of: app.tab) { _, tab in opened.insert(tab); app.voice.stop() }
    }

    @ViewBuilder private func home(_ tab: AppTab) -> some View {
        switch tab {
        case .home: HomeScreen()
        case .dash: DashScreen()
        case .garage: GarageScreen()
        }
    }
}

/// Three words, no pictures. The one you're on has a bar above it.
struct TabStrip: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button { if app.tab == tab { app.home() } else { app.tab = tab } } label: {
                    Text(tab.title).font(Archivo.fixed(16, app.tab == tab ? 720 : 560))
                        .foregroundStyle(app.tab == tab ? Look.ink : Look.soft)
                        .padding(.top, 15).padding(.bottom, 13)
                        .overlay(alignment: .top) { if app.tab == tab { Look.ink.frame(height: 3) } }
                        .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(app.tab == tab ? .isSelected : [])
                .accessibilityIdentifier("tab-" + tab.rawValue)
            }
        }
        .overlay(alignment: .top) { Rule() }
        .background(Look.page.ignoresSafeArea(edges: .bottom))
    }
}

struct PageView: View {
    let page: Page
    var body: some View {
        switch page {
        case let .light(s): HowScreen(sign: s)
        case let .answer(s, i): LightAnswer(sign: s, state: i)
        case .allLights: AllLightsScreen()
        case let .describe(t): DescribeScreen(text: t)
        case .messages: MessagesScreen()
        case let .message(i): MessageAnswer(index: i)
        case .symptoms: SymptomsScreen()
        case let .symptom(id): SymptomAnswer(id: id)
        case .results: ResultsScreen()
        case let .pick(_, id): PickScreen(match: id)
        case let .together(l): TogetherScreen(lit: l)
        case let .questions(l): QuestionsScreen(lit: l)
        case let .next(l, a): NextScreen(lit: l, answers: a)
        case .roadside: RoadsideScreen()
        case let .emergency(id): EmergencyScreen(id: id)
        case .startup: StartupScreen()
        case .systems: SystemsScreen()
        case let .system(id): SystemScreen(id: id)
        case .buttons: ButtonsScreen()
        case let .button(id): ButtonScreen(id: id)
        case .hood: HoodScreen()
        case let .ask(q): AskScreen(question: q)
        case let .gauge(id): DashScreen(start: id, isTab: false)
        case let .car(id): CarScreen(id: id)
        case let .history(id): HistoryScreen(id: id)
        case let .incident(id): IncidentScreen(id: id)
        case let .report(id): ReportScreen(id: id)
        case .offline: OfflineScreen()
        case let .service(id): ServiceScreen(id: id)
        case let .recalls(id): RecallsScreen(id: id)
        case .reader: ReaderScreen()
        case let .facts(id): FactsScreen(id: id)
        case let .source(s): SourceScreen(source: s)
        case let .notCovered(id): NotCoveredScreen(id: id)
        case .settings: SettingsScreen()
        case .about: AboutScreen()
        }
    }
}

struct CoverView: View {
    let cover: Cover
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        switch cover {
        case .addCar: AddCarFlow()
        case .camera: CameraScreen()
        case let .pickLights(have): PickLightsScreen(have: have)
        case let .editCar(id): EditCarScreen(id: id)
        case .vin: AddCarFlow(startsWithVIN: true)
        }
    }
}

/// Hiding the system's bar also turns off swiping back. This turns it on again.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() { super.viewDidLoad(); interactivePopGestureRecognizer?.delegate = self }
    public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { viewControllers.count > 1 }
}

/// Opens a given screen for pictures and tests.
@MainActor enum Opener {
    static func run(_ app: AppModel) {
        #if DEBUG
        guard let open = Launch.open else { return }
        let car = app.car?.id ?? UUID(), first = app.garage.incidents.first?.id ?? UUID()
        let parts = open.split(separator: ":", maxSplits: 2).map(String.init), a = parts.count > 1 ? parts[1] : "", b = parts.count > 2 ? parts[2] : ""
        let three = a.split(separator: ",").map { LitLight(String($0)) }
        func go(_ p: Page...) { app.paths[app.tab] = p }
        switch parts[0] {
        case "home": break
        case "dash": app.tab = .dash
        case "garage": app.tab = .garage
        case "gauge": go(.gauge(a))
        case "light": go(.light(a))
        case "answer": go(.answer(a, Int(b)))
        case "lights": go(.allLights)
        case "describe": go(.describe(a == "mic" ? "\u{1F3A4}" : a))
        case "messages": go(.messages)
        case "message": if let i = app.guide.allMessages.firstIndex(where: { $0.text.localizedCaseInsensitiveContains(a) }) { go(.message(i)) }
        case "symptoms": go(.symptoms)
        case "symptom": go(.symptom(a))
        case "camera": app.cover = .camera
        case "add", "other", "version", "ready": app.cover = .addCar
        case "location": go(.roadside)
        case "vin": app.cover = .vin
        case "pickLights": app.cover = .pickLights([a])
        case "edit": app.cover = .editCar(car)
        case "photo": Task { await photo(app, a, then: b) }
        case "together": go(.together(three))
        case "questions": go(.questions(three))
        case "next": go(.next(three, Dictionary(uniqueKeysWithValues: b.split(separator: ",").map { p in let kv = p.split(separator: "="); return (String(kv[0]), String(kv[1])) })))
        case "roadside": go(.roadside)
        case "emergency": go(.emergency(a))
        case "startup": go(.startup)
        case "systems": go(.systems)
        case "system": go(.system(a))
        case "buttons": go(.buttons)
        case "button": go(.button(a))
        case "hood": go(.hood)
        case "ask": go(.ask(a))
        case "car": app.tab = .garage; go(.car(car))
        case "history": app.tab = .garage; go(.history(car))
        case "incident": app.tab = .garage; go(.incident(app.garage.incidents.dropFirst(Int(a) ?? 0).first?.id ?? first))
        case "report": app.tab = .garage; go(.report(car))
        case "offline": app.tab = .garage; go(.offline)
        case "service": app.tab = .garage; go(.service(car))
        case "recalls": app.tab = .garage; go(.recalls(car))
        case "reader": app.tab = .garage; go(.reader)
        case "facts": app.tab = .garage; go(.facts(car))
        case "source": if let s = app.guide.light(a)?.states.first?.source { go(.source(s)) }
        case "notCovered": go(.notCovered(car))
        case "settings": app.tab = .garage; go(.settings)
        case "about": app.tab = .garage; go(.about)
        default: break
        }
        #endif
    }
    #if DEBUG
    static func demo(_ name: String) -> UIImage? { Bundle.main.path(forResource: name, ofType: "jpg").flatMap(UIImage.init(contentsOfFile:)) }
    private static func photo(_ app: AppModel, _ name: String, then: String) async {
        guard let image = demo(name) else { return }
        await app.read(image)
        if then == "pick", let id = app.photo?.id, let m = app.photo?.matches.first(where: { !$0.isClear }) ?? app.photo?.matches.first { app.open(.pick(id, m.id)) }
    }
    #endif
}
