import SwiftUI

struct WorkoutBlock: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let minutes: Int
    let symbol: String

    var seconds: Int { max(1, minutes * 60) }
}

struct WorkoutPlan: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let minutes: Int
    let intensity: String
    let symbol: String
    let tint: Color
    let background: Color
    let isOutdoor: Bool
    let blocks: [WorkoutBlock]

    var placeLabel: String { isOutdoor ? "室外" : "室内" }

    var blockSummary: String {
        blocks.map(\.title).joined(separator: " · ")
    }

    static func recommended(for weather: WeatherSnapshot) -> WorkoutPlan {
        weather.isIndoorRecommended ? .indoorMain : .outdoorWalk
    }

    static let all: [WorkoutPlan] = [
        .indoorMain,
        .outdoorWalk,
        .neck,
        .core,
        .sleep
    ]

    static let indoorMain = WorkoutPlan(
        id: "indoor-main",
        title: "室内轻有氧 + 拉伸",
        subtitle: "公寓友好 · 无跳跃 · 无器械",
        minutes: 20,
        intensity: "低强度",
        symbol: "figure.walk.motion",
        tint: AppTheme.sageDeep,
        background: AppTheme.sageSoft,
        isOutdoor: false,
        blocks: [
            WorkoutBlock(
                id: "warmup",
                title: "关节热身",
                detail: "转转手腕脚踝，慢慢把身体叫醒",
                minutes: 3,
                symbol: "figure.walk"
            ),
            WorkoutBlock(
                id: "walk",
                title: "原地快走",
                detail: "摆起手臂，脚步轻一点，不用跳",
                minutes: 12,
                symbol: "figure.walk.motion"
            ),
            WorkoutBlock(
                id: "stretch",
                title: "全身拉伸",
                detail: "腿后侧、肩背都照顾到，呼吸放慢",
                minutes: 5,
                symbol: "figure.flexibility"
            )
        ]
    )

    static let outdoorWalk = WorkoutPlan(
        id: "outdoor-walk",
        title: "出门走走",
        subtitle: "天气舒服 · 公园快走 · 看看天空",
        minutes: 30,
        intensity: "低强度",
        symbol: "figure.walk.motion",
        tint: AppTheme.sky,
        background: AppTheme.skySoft,
        isOutdoor: true,
        blocks: [
            WorkoutBlock(
                id: "outdoor-warmup",
                title: "慢走热身",
                detail: "先按平时的速度走一小段，让呼吸跟上",
                minutes: 5,
                symbol: "figure.walk"
            ),
            WorkoutBlock(
                id: "outdoor-brisk",
                title: "快走或慢跑",
                detail: "能说话但有点喘的节奏，累了就走慢一点",
                minutes: 20,
                symbol: "figure.run"
            ),
            WorkoutBlock(
                id: "outdoor-stretch",
                title: "拉伸回家",
                detail: "扶墙拉一拉小腿和大腿，别急着坐下",
                minutes: 5,
                symbol: "figure.flexibility"
            )
        ]
    )

    static let neck = WorkoutPlan(
        id: "neck",
        title: "肩颈放松",
        subtitle: "久坐救星 · 坐着也能做",
        minutes: 8,
        intensity: "放松",
        symbol: "figure.flexibility",
        tint: AppTheme.coralDeep,
        background: AppTheme.peachSoft,
        isOutdoor: false,
        blocks: [
            WorkoutBlock(
                id: "neck-1",
                title: "肩颈环绕",
                detail: "肩膀向后画圈，动作慢一点，不要耸肩",
                minutes: 4,
                symbol: "arrow.triangle.2.circlepath"
            ),
            WorkoutBlock(
                id: "neck-2",
                title: "上背拉伸",
                detail: "双手向前推，把后背轻轻拱起来",
                minutes: 4,
                symbol: "figure.flexibility"
            )
        ]
    )

    static let core = WorkoutPlan(
        id: "core",
        title: "核心唤醒",
        subtitle: "垫上完成 · 无器械",
        minutes: 10,
        intensity: "中等",
        symbol: "figure.core.training",
        tint: AppTheme.sageDeep,
        background: AppTheme.sageSoft,
        isOutdoor: false,
        blocks: [
            WorkoutBlock(
                id: "core-1",
                title: "死虫式",
                detail: "腰贴住垫子，对侧手脚慢慢伸出去",
                minutes: 4,
                symbol: "figure.core.training"
            ),
            WorkoutBlock(
                id: "core-2",
                title: "臀桥",
                detail: "脚跟发力抬起臀部，停一秒再落下",
                minutes: 3,
                symbol: "figure.core.training"
            ),
            WorkoutBlock(
                id: "core-3",
                title: "平板支撑",
                detail: "能撑多久算多久，腰不要塌",
                minutes: 3,
                symbol: "figure.core.training"
            )
        ]
    )

    static let sleep = WorkoutPlan(
        id: "sleep",
        title: "睡前拉伸",
        subtitle: "助眠 · 低强度",
        minutes: 12,
        intensity: "放松",
        symbol: "moon.fill",
        tint: Color(hex: 0x8B7BA8),
        background: Color(hex: 0xF1EDF7),
        isOutdoor: false,
        blocks: [
            WorkoutBlock(
                id: "sleep-1",
                title: "婴儿式",
                detail: "额头放松，跟着呼吸把背拉长",
                minutes: 4,
                symbol: "moon.fill"
            ),
            WorkoutBlock(
                id: "sleep-2",
                title: "腿后侧拉伸",
                detail: "坐姿前倾，膝盖可以微微弯",
                minutes: 4,
                symbol: "figure.flexibility"
            ),
            WorkoutBlock(
                id: "sleep-3",
                title: "深呼吸",
                detail: "吸气数四拍，呼气数六拍，慢慢安静下来",
                minutes: 4,
                symbol: "wind"
            )
        ]
    )

    static let alternatives: [WorkoutPlan] = [.neck, .core, .sleep]
}
