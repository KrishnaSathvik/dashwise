import Testing
@testable import DashwiseKit

@Test func plainWords() {
    #expect("Lámpara: ABS / VDC-off  don\u{2019}t".plain == "lampara abs vdc off dont")
}
