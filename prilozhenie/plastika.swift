// Размеры персонажа, предметы в руках и жесты. Одна клетка — 1/16 роста; ноги на y=23, туловище по центру x=15.
import Foundation

enum Vid: String, CaseIterable { case pokoj, spit, slushaet, dumaet, chitaet, pishet, govorit }

struct Kletka {
    let x, y, w, h: Double
    let cvet: Int
    init(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int) {
        self.x = x; self.y = y; self.w = w; self.h = h; cvet = c
    }
}

enum Plastika {
    static let telo = CGRect(x: 60, y: 30, width: 80, height: 60)
    static let leva = CGRect(x: -20, y: 20, width: 24, height: 20)
    static let prava = CGRect(x: 76, y: 20, width: 24, height: 20)
    static let glaza = CGRect(x: 0, y: 36, width: 80, height: 14)
    static let glazL = CGRect(x: 10, y: 1, width: 10, height: 12)
    static let glazR = CGRect(x: 60, y: 1, width: 10, height: 12)
    static let nogi = [60.0,80,110,130].map { CGRect(x:$0,y:10,width:10,height:24) }
    static func slog(_ o: Double) -> Double { o < 0.15 ? zakryt : min(1,0.24+o*0.8) }
    static let rot = CGRect(x:30,y:14,width:20,height:16), usta = 0x3B110A, zakryt = 0.22
    static let bezSlov = [0.22,0.56,1,0.67,0.22,0.79,0.45,0.22,0.22], fraza = 1.24
    /// Крышка со стороны зрителя. Светлая грань, две петли и маленький бирюзовый ромб.
    static let kryshka = [
        Kletka(5,14,20,8,0x292F3C), Kletka(6,13,18,1,0xCED4DF),
        Kletka(6,14,18,7,0x727E92), Kletka(6,20,18,1,0x566175),
        Kletka(14,15,2,4,0xA2F7D9), Kletka(13,16,4,2,0xA2F7D9),
        Kletka(4,22,22,1,0xB7BDCB), Kletka(7,21,3,1,0x485163), Kletka(20,21,3,1,0x485163)
    ]
    /// Ручка проходит за ладонью. Дощечка над плечом, нижняя кромка выше макушки.
    static func tablichka(_ vopros: Bool) -> [Kletka] {
        let fon = vopros ? 0xFFCF69 : 0x932F36, tinta = vopros ? 0x342419 : 0xFFF4DF
        var a = [Kletka(24,5,2,7,0x613D32), Kletka(24,5,1,7,0xF6C48A),
                 Kletka(19,-5,12,11,0x422923), Kletka(19,-5,12,10,fon)]
        if vopros {
            a += [Kletka(23,-4,4,1,tinta), Kletka(22,-3,2,2,tinta), Kletka(26,-3,2,3,tinta),
                  Kletka(24,0,3,1,tinta), Kletka(24,1,2,1,tinta), Kletka(24,3,2,1,tinta)]
        } else {
            a += [Kletka(23.5,-4,3,5,tinta), Kletka(21.5,-1,1,3,tinta), Kletka(27.5,-1,1,3,tinta),
                  Kletka(22.5,2,5,1,tinta), Kletka(24,3,2,1,tinta)]
            for i in 0..<9 { a.append(Kletka(19.5+Double(i),-4+Double(i),2.5,1,fon)) }
            for i in 0..<9 { a.append(Kletka(20+Double(i),-4+Double(i),1.5,1,0xFFAB82)) }
        }
        return a
    }
    static let radius = 600.0, zabyt = 3.0
    /// Смещение от середины глаз в точках Мака → сдвиг в клетках, y вниз.
    static func vzglyad(_ dx: Double, _ dy: Double) -> CGPoint {
        let d = hypot(dx,dy)
        guard d < radius else { return .zero }
        let a = min(1,(radius-d)/140) / max(10,d)
        return CGPoint(x:(dx*a*2).rounded()/2, y:(-dy*a*2).rounded()/2)
    }
}

/// Небольшой наклон к собеседнику, раскрытые ладони, задумчивый кивок или короткий взмах.
struct Zhest {
    let lev, prav, naklon, kivok, sek: Double
    static let vse = [
        Zhest(lev:-0.56, prav:0.05, naklon:0.068, kivok:0.96, sek:0.52),
        Zhest(lev:-0.07, prav:0.64, naklon:-0.065, kivok:0.98, sek:0.60),
        Zhest(lev:-0.45, prav:0.45, naklon:0, kivok:0.92, sek:0.44),
        Zhest(lev:-0.29, prav:0.08, naklon:-0.083, kivok:0.95, sek:0.69),
        Zhest(lev:-0.06, prav:0.38, naklon:0.08, kivok:0.94, sek:0.55),
        Zhest(lev:-0.65, prav:0.52, naklon:0.03, kivok:1.045, sek:0.68)
    ]
    static let vremena = [0.0,0.27,0.56,1.0]
    static func volna(_ v: Double, ot: Double = 0) -> [Double] { [ot,v,ot + (v-ot)*0.76,ot] }
}
