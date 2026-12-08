// SPDX-License-Identifier: MIT
// The time left in the whole build: the expected time of each step (the forecast's plan| lines: this Mac's last comparable build, or typical times), corrected by how
// fast the steps run this time. The engine's own estimate covers only the step it is running. Plain Foundation, so tests/test_build_estimate.py can compile it alone
import Foundation

struct BuildEstimate {
    struct Step { let part: Int; let name: String; let seconds: Double }
    private(set) var plan: [Step] = []
    private var at = -1                       // the last step of the plan that started
    private var planned = false               // the running step is plan[at] (else the engine runs one the plan does not have)
    private var running = false
    private var took: Double = 0, expected: Double = 0   // the finished long steps: what they took and what the plan said

    init() {}
    init(forecast: String) {
        plan = forecast.components(separatedBy: "\n").compactMap { line in
            let p = line.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            guard p.count == 4, p[0] == "plan", let part = Int(p[1]), let seconds = Double(p[3]) else { return nil }
            return Step(part: part, name: p[2], seconds: seconds)
        }
    }

    mutating func start(part: Int, name: String) {
        running = true
        if let i = plan.indices.first(where: { $0 > at && plan[$0].part == part && plan[$0].name == name }) { at = i; planned = true } else { planned = false }
    }

    mutating func finish(seconds: Double) {
        // A step kept from the last build takes a few seconds: it says nothing about the speed of this one
        if running && planned && plan[at].seconds >= 60 && seconds >= plan[at].seconds / 3 { took += seconds; expected += plan[at].seconds }
        running = false
    }

    /// Seconds left; nil without a plan. stepElapsed: the running step's time so far; eta: the engine's estimate of what is left of it
    func remaining(stepElapsed: Double, eta: Double?) -> Double? {
        guard !plan.isEmpty else { return nil }
        let current = running && planned ? plan[at].seconds : 0
        var t = took, e = expected
        if current >= 60, let eta = eta { t += stepElapsed + eta; e += current }
        let speed = e > 0 ? min(max(t / e, 0.5), 3.0) : 1.0
        let ofStep = running ? (eta ?? max(current * speed - stepElapsed, 0)) : 0
        return ofStep + speed * plan.dropFirst(at + 1).reduce(0) { $0 + $1.seconds }
    }
}
