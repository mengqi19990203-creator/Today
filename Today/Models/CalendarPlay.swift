import SwiftUI

enum CalendarPlayKind: String, CaseIterable {
    case doodle
    case relief
    case record
    case ritual
    case game
    case rest

    var title: String {
        switch self {
        case .doodle: return "随手画"
        case .relief: return "松一松"
        case .record: return "记一下"
        case .ritual: return "小仪式"
        case .game: return "玩一下"
        case .rest: return "发个呆"
        }
    }

    var symbol: String {
        switch self {
        case .doodle: return "scribble.variable"
        case .relief: return "wind"
        case .record: return "pencil.line"
        case .ritual: return "sparkles"
        case .game: return "dice.fill"
        case .rest: return "moon.stars.fill"
        }
    }

    var tint: Color {
        switch self {
        case .doodle: return AppTheme.coral
        case .relief: return AppTheme.sageDeep
        case .record: return AppTheme.sky
        case .ritual: return AppTheme.coralDeep
        case .game: return Color(hex: 0x8B7BB5)
        case .rest: return AppTheme.secondaryInk
        }
    }

    var soft: Color {
        switch self {
        case .doodle: return AppTheme.peachSoft
        case .relief: return AppTheme.sageSoft
        case .record: return AppTheme.skySoft
        case .ritual: return AppTheme.butterSoft
        case .game: return Color(hex: 0xF3EEFA)
        case .rest: return Color(hex: 0xF4F1EE)
        }
    }
}

struct CalendarPlay: Equatable, Identifiable {
    let kind: CalendarPlayKind
    let title: String
    let detail: String

    /// 用类别 + 标题做稳定标识，玩法顺序调整也不会改变已收藏/已选中的记录。
    var id: String { "\(kind.rawValue)-\(title)" }
}

enum CalendarPlaybook {
    static let plays: [CalendarPlay] = [
        CalendarPlay(kind: .doodle, title: "画一颗今天的太阳", detail: "它不用圆，也不用是黄色的。想到什么就画什么。"),
        CalendarPlay(kind: .relief, title: "写下一个想删掉的烦恼", detail: "写小一点，然后用力把它划掉。"),
        CalendarPlay(kind: .record, title: "记下一件今天让你笑的事", detail: "再小也算，比如电梯刚好停在你这层。"),
        CalendarPlay(kind: .ritual, title: "给自己泡一杯认真喝的茶", detail: "不看手机，只喝三口，喝完再回去忙。"),
        CalendarPlay(kind: .game, title: "和镜子里的自己猜拳", detail: "三局两胜，输了就笑一下。"),
        CalendarPlay(kind: .rest, title: "允许自己什么都不做五分钟", detail: "五分钟就好，世界不会因为这段空白塌掉。"),
        CalendarPlay(kind: .doodle, title: "画一朵只开在今天的花", detail: "花瓣几片，你说了算。"),
        CalendarPlay(kind: .relief, title: "把烦恼吹进一个气球", detail: "在心里给它打气，然后“啪”地放掉。"),
        CalendarPlay(kind: .record, title: "写下今天最普通的一个瞬间", detail: "普通到差点忘记的那一种。"),
        CalendarPlay(kind: .ritual, title: "出门前对自己说：今天这样就很好", detail: "说完再开门。"),
        CalendarPlay(kind: .game, title: "给今天起一个奇怪的名字", detail: "比如：橘子汽水加冰日。"),
        CalendarPlay(kind: .rest, title: "把肩膀放下来十秒", detail: "吸气抬肩，呼气放下，重复三次。"),
        CalendarPlay(kind: .doodle, title: "画一只你今天的动物", detail: "不用像，像你的心情就行。"),
        CalendarPlay(kind: .relief, title: "把“我应该”改成“我可以”", detail: "挑一件今天的小事，换个说法。"),
        CalendarPlay(kind: .record, title: "拍一张今天的光", detail: "窗边、灯下、路上的影子都可以。"),
        CalendarPlay(kind: .ritual, title: "给明天的自己留一句暗号", detail: "明天看到时，只有你懂。"),
        CalendarPlay(kind: .game, title: "找三样红色的东西", detail: "像小时候那样，认真找。"),
        CalendarPlay(kind: .rest, title: "听一首歌，只听歌", detail: "放下手里的事，从头听到尾。"),
        CalendarPlay(kind: .doodle, title: "画一条没有尽头的路", detail: "画到纸边就停，也算走了一段。"),
        CalendarPlay(kind: .relief, title: "把一件小事留到明天", detail: "不是拖延，是今天先放过自己。"),
        CalendarPlay(kind: .record, title: "写下一个最近学会的词", detail: "单词、方言、口头禅都行。"),
        CalendarPlay(kind: .ritual, title: "认真洗一次手", detail: "感受水温，慢慢数到二十。"),
        CalendarPlay(kind: .game, title: "给路边的一棵树取名字", detail: "下次见面要记得打招呼。"),
        CalendarPlay(kind: .rest, title: "闭眼听十秒周围的声音", detail: "最远的那一个是什么？"),
        CalendarPlay(kind: .doodle, title: "画一个今天的天气", detail: "不用看天气预报，用你的体感。"),
        CalendarPlay(kind: .relief, title: "把手机倒扣十分钟", detail: "十分钟里，只做眼前这一件事。"),
        CalendarPlay(kind: .record, title: "记下今天最想重来的一刻", detail: "写下来，就不用一直想了。"),
        CalendarPlay(kind: .ritual, title: "把最好吃的那口留给自己", detail: "最后吃，慢慢吃。"),
        CalendarPlay(kind: .game, title: "用三个词形容今天", detail: "不能是“还行”和“一般”。"),
        CalendarPlay(kind: .rest, title: "走到窗边看一会儿远处", detail: "让眼睛也放个假。"),
        CalendarPlay(kind: .doodle, title: "画一只会飞的鱼", detail: "它今天不用待在水里。"),
        CalendarPlay(kind: .relief, title: "把没回的消息先放一放", detail: "不是所有消息都要立刻回。"),
        CalendarPlay(kind: .record, title: "写下一句今天听到的话", detail: "好笑、好听，或者让你停了一下。"),
        CalendarPlay(kind: .ritual, title: "出门前摸一摸口袋", detail: "确认钥匙、手机，还有一点好心情。"),
        CalendarPlay(kind: .game, title: "在房间里找一个圆形", detail: "找到三个就赢。"),
        CalendarPlay(kind: .rest, title: "今天早一点关灯", detail: "把黑夜还给黑夜。"),
        CalendarPlay(kind: .doodle, title: "画一个专属你的印章", detail: "以后每页都可以盖一下。"),
        CalendarPlay(kind: .relief, title: "把一件“必须”改成“想要”", detail: "换一个字，重量就不一样。"),
        CalendarPlay(kind: .record, title: "写下今天吃到的味道", detail: "甜、咸、辣，或者像小时候。"),
        CalendarPlay(kind: .ritual, title: "给自己写一张小奖状", detail: "今天坚持到这里，值得。"),
        CalendarPlay(kind: .game, title: "用左手做一件小事", detail: "刷牙、拿杯子，随便挑一件。"),
        CalendarPlay(kind: .rest, title: "把待办清单合上五分钟", detail: "不看不代表不做。"),
        CalendarPlay(kind: .doodle, title: "画一片今天的云", detail: "如果天是空的，就画你心里的那朵。"),
        CalendarPlay(kind: .relief, title: "把肩膀上的事分一半给明天", detail: "明天的事，明天再扛。"),
        CalendarPlay(kind: .record, title: "记下今天的一个“第一次”", detail: "第一次走那条路也算。"),
        CalendarPlay(kind: .ritual, title: "睡前对自己说：辛苦了", detail: "声音小一点也没关系。"),
        CalendarPlay(kind: .game, title: "给今天打分，再给明天许个愿", detail: "分数只给你自己看。"),
        CalendarPlay(kind: .rest, title: "发一会儿呆，不解释", detail: "什么都不想，也是一种休息。"),
        CalendarPlay(kind: .doodle, title: "画一个能装下烦恼的盒子", detail: "把今天的事都放进去，盖上盖子。"),
        CalendarPlay(kind: .relief, title: "把一件小事做到“差不多”就好", detail: "完成比完美重要。"),
        CalendarPlay(kind: .record, title: "写下一个今天想感谢的人", detail: "不用发出去，记得就好。"),
        CalendarPlay(kind: .ritual, title: "喝一杯温水", detail: "慢慢喝完，别急着下一件事。"),
        CalendarPlay(kind: .game, title: "找一个像动物的影子", detail: "找不到就画一个。"),
        CalendarPlay(kind: .rest, title: "提前十分钟躺下", detail: "不刷手机，就躺着。"),
        CalendarPlay(kind: .doodle, title: "画一条今天的波浪线", detail: "跟着呼吸画，快慢都行。"),
        CalendarPlay(kind: .relief, title: "把心里的“万一”写下来", detail: "写完看看，有几个真的会发生？"),
        CalendarPlay(kind: .record, title: "记下今天走过的一条路", detail: "路名、树、转角，随便写。"),
        CalendarPlay(kind: .ritual, title: "出门前照一下镜子，笑一下", detail: "假装开心也有用。"),
        CalendarPlay(kind: .game, title: "给今天编一个超能力", detail: "比如：让电梯永远等你。"),
        CalendarPlay(kind: .rest, title: "把眼睛闭上一分钟", detail: "不睡，只是关上。"),
        CalendarPlay(kind: .doodle, title: "画一个只属于今天的涂鸦", detail: "不用有主题，手往哪走都行。"),
        CalendarPlay(kind: .relief, title: "把一件小事交给运气", detail: "抛硬币决定，然后不反悔。"),
        CalendarPlay(kind: .record, title: "写下今天的一个小进步", detail: "哪怕只是早起了五分钟。"),
        CalendarPlay(kind: .ritual, title: "给自己留一盏小灯", detail: "让房间有一点不黑。"),
        CalendarPlay(kind: .game, title: "用三个表情总结今天", detail: "发给自己也算。"),
        CalendarPlay(kind: .rest, title: "今天不急着变好", detail: "停在原地，也是一种状态。"),
        CalendarPlay(kind: .doodle, title: "画今天的月亮", detail: "白天也可以画。"),
        CalendarPlay(kind: .relief, title: "把“我不行”换成“我试试”", detail: "小声说一遍就行。"),
        CalendarPlay(kind: .record, title: "记下今天想记住的一个声音", detail: "风、脚步，或者谁的笑。"),
        CalendarPlay(kind: .ritual, title: "整理一下桌面的一角", detail: "只整理一小块就好。"),
        CalendarPlay(kind: .game, title: "给明天留一个小惊喜", detail: "藏一颗糖，或者一句纸条。"),
        CalendarPlay(kind: .rest, title: "对自己说：今天这样就很好", detail: "不用更好，这样就好。")
    ]

    static func play(for date: Date) -> CalendarPlay {
        let key = CalendarDayKey.key(for: date)
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        let index = Int(hash % UInt64(plays.count))
        return plays[index]
    }

    static func play(id: String) -> CalendarPlay? {
        plays.first { $0.id == id }
    }

    static func plays(in kind: CalendarPlayKind?) -> [CalendarPlay] {
        guard let kind else { return plays }
        return plays.filter { $0.kind == kind }
    }

    /// 换一个时尽量换到别的类别，避免连续两次都是同一种玩法。
    static func randomAlternative(to current: CalendarPlay) -> CalendarPlay {
        let pool = plays.filter { $0.kind != current.kind }
        return pool.randomElement() ?? plays.randomElement() ?? current
    }
}
