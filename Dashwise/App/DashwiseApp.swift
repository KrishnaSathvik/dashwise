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
                .tint(Look.link)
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
            if hasStarted { tabs } else { WelcomeScreen { hasStarted = true } }
        }
        .background(Look.page.ignoresSafeArea())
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
        case .car: CarScreen()
        case .saved: SavedScreen()
        case .help: HelpScreen()
        }
    }
}

struct TabStrip: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let on = app.tab == tab
                Button { if on { app.home() } else { app.tab = tab } } label: {
                    VStack(spacing: 3) {
                        Image(systemName: on ? tab.icon + ".fill" : tab.icon).font(.system(size: 22, weight: .medium)).frame(height: 27)
                        Text(tab.title).font(Letters.fixed(11, on ? 600 : 520))
                    }
                    .foregroundStyle(on ? Look.link : Look.soft)
                    .padding(.top, 8).padding(.bottom, 2).frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab-" + tab.rawValue)
                .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.icon) }
            }
        }
        .padding(.horizontal, 10)
        .overlay(alignment: .top) { Rule() }
        .background(Look.page.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isTabBar)
    }
}

struct PageView: View {
    let page: Page
    var body: some View {
        switch page {
        case let .check(s): CheckScreen(sign: s)
        case let .flashing(s): FlashingScreen(sign: s)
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
        case .roadside: HelpScreen(isTab: false)
        case .learn: LearnScreen()
        case .dash: DashScreen()
        case let .emergency(id): EmergencyScreen(id: id)
        case .startup: StartupScreen()
        case .systems: SystemsScreen()
        case let .system(id): SystemScreen(id: id)
        case .buttons: ButtonsScreen()
        case let .button(id): ButtonScreen(id: id)
        case .hood: HoodScreen()
        case let .ask(q): AskScreen(question: q)
        case let .gauge(id): DashScreen(start: id)
        case let .saved(id, isNew): SavedItemScreen(id: id, isNew: isNew)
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
        case "saved": app.tab = .saved
        case "help": app.tab = .help
        case "dash": go(.dash)
        case "gauge": go(.gauge(a))
        case "check": go(.check(a))
        case "flashing": go(.flashing(a))
        case "answer": go(.answer(a, Int(b)))
        case "lights": go(.allLights)
        case "describe": go(.describe(a == "mic" ? "\u{1F3A4}" : a))
        case "messages": go(.messages)
        case "message": if let i = app.guide.allMessages.firstIndex(where: { $0.text.localizedCaseInsensitiveContains(a) }) { go(.message(i)) }
        case "symptoms": go(.symptoms)
        case "symptom": go(.symptom(a))
        case "camera": app.cover = .camera
        case "add", "make", "other", "year": app.cover = .addCar
        case "location": app.tab = .help
        case "vin": app.cover = .vin
        case "pickLights": app.cover = .pickLights([a])
        case "edit": app.cover = .editCar(car)
        case "photo": Task { await photo(app, a, then: b) }
        case "together": go(.together(three))
        case "questions": go(.questions(three))
        case "next": go(.next(three, Dictionary(uniqueKeysWithValues: b.split(separator: ",").map { p in let kv = p.split(separator: "="); return (String(kv[0]), String(kv[1])) })))
        case "emergency": app.tab = .help; go(.emergency(a))
        case "startup": go(.startup)
        case "systems": go(.systems)
        case "system": go(.system(a))
        case "buttons": go(.buttons)
        case "button": go(.button(a))
        case "hood": go(.hood)
        case "ask": go(.ask(a))
        case "car": app.tab = .car
        case "learn": app.tab = .car; go(.learn)
        case "item": app.tab = .saved; go(.saved(app.garage.incidents.dropFirst(Int(a) ?? 0).first?.id ?? first, isNew: b == "new"))
        case "report": app.tab = .saved; go(.report(nil))
        case "offline": go(.offline)
        case "service": app.tab = .car; go(.service(car))
        case "recalls": app.tab = .car; go(.recalls(car))
        case "reader": app.tab = .car; go(.reader)
        case "facts": app.tab = .car; go(.facts(car))
        case "source": if let s = app.guide.light(a)?.states.first?.source { go(.source(s)) }
        case "notCovered": go(.notCovered(car))
        case "settings": go(.settings)
        case "about": go(.about)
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
