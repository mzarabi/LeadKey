import Testing
@testable import LeadKey

struct AppHistoryTests {
    @Test func startsEmpty() {
        let history = AppHistory<Int>()
        #expect(history.current == nil && history.previous == nil)
    }

    @Test func remembersThePreviousApp() {
        var history = AppHistory<Int>()
        history.record(1)
        history.record(2)
        #expect(history.current == 2 && history.previous == 1)
    }

    @Test func repeatedActivationKeepsThePrevious() {
        var history = AppHistory<Int>()
        history.record(1)
        history.record(2)
        history.record(2)
        #expect(history.previous == 1)
    }

    @Test func togglingSwapsTheTwo() {
        var history = AppHistory<Int>()
        history.record(1)
        history.record(2)
        history.record(1)
        #expect(history.current == 1 && history.previous == 2)
    }
}
