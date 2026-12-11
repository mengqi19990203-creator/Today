import Foundation

/// 用户设置的学习目标，和“今天实际生效的目标”分开：
/// 今天已经学过更多时，今日词单不会缩短到已学数量以下。
struct StudyPlan: Decodable, Equatable {
    let wordGoal: Int
    let sentenceGoal: Int
}
