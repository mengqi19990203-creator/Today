# Today · iOS

在「今天」一页里学英语、做运动、记心情。当天学过至少一个词并完成一次运动，就会自动打卡。

**[下载 iOS 版](https://github.com/mengqi19990203-creator/Today/releases/latest)** · iOS 16+ · [Android 版](https://github.com/mengqi19990203-creator/Today-Android)

发布页提供未签名的 `.ipa`，需要自行签名后才能安装到 iPhone。

## 每天怎么用

- 在「学习」里设置每天的单词和例句数量。内置词库涵盖四六级、考研、雅思、托福和 GRE。
- 在「运动」里根据天气选择室内训练或户外快走，跟着计时完成一组。
- 点开日历上的某一天，记下心情、写一句话，或画一张涂鸦。

词库和进度保存在手机上，离线也能学习。天气更新和城市搜索需要联网。

## 用 Xcode 运行

用 Xcode 打开 [Today.xcodeproj](Today.xcodeproj)，选择 `Today` 和 iPhone 模拟器，按 `⌘R`。真机调试需先设置签名团队。

当前 App 在本地计算学习进度和打卡记录，无需启动 [FastAPI 后端](backend/README.md)。
