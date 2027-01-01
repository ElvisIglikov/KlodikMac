// Направление взгляда приходит с движением мыши. Единственный таймер покоя — один раз через три секунды.
import AppKit

final class Vzor {
    private weak var f: Figura?
    private var vozvrat: Timer?, poslednyaya: CGPoint?
    private(set) var cel = CGPoint.zero, smena = 0
    func start(_ f: Figura) { self.f = f }
    func sledi(_ p: CGPoint, _ telo: CGRect) {
        guard p != poslednyaya, let f else { return }; poslednyaya = p
        guard !f.tiho && f.vid != .spit && f.scena.ta != .spit else { return sbros() }
        let c = Plastika.vzglyad(p.x - telo.midX, p.y - (telo.minY + 0.79*telo.height))
        if c == .zero { return sbros() }
        if c != cel { naprav(c) }
        if let vozvrat { vozvrat.fireDate = Date(timeIntervalSinceNow:Plastika.zabyt) }
        else { vozvrat = Timer.scheduledTimer(withTimeInterval:Plastika.zabyt, repeats:false) { [weak self] _ in self?.sbros() } }
    }
    func sbros(srazu: Bool = false) {
        vozvrat?.invalidate(); vozvrat = nil
        if cel != .zero || srazu { naprav(.zero,srazu:srazu) }
    }
    private func naprav(_ p: CGPoint, srazu: Bool = false) {
        guard let f else { return }; cel = p; smena += 1
        f.sdvigGlaz(p, srazu)
        let ot = f.scena.vzor, n = smena
        if srazu || f.scena.risunok == nil { f.scena.vzor = p; return }
        // Рисованные кадры проходят через половинки клетки, даже если мышь перескочила через весь экран.
        for i in 1...4 {
            DispatchQueue.main.asyncAfter(deadline:.now() + Double(i)*0.045) { [weak self,weak f] in
                guard self?.smena == n, let f else { return }
                func shag(_ a: CGFloat,_ b: CGFloat) -> CGFloat { ((a + (b-a)*CGFloat(i)/4)*2).rounded()/2 }
                f.scena.vzor = CGPoint(x:shag(ot.x,p.x), y:shag(ot.y,p.y))
            }
        }
    }
}
