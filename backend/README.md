# Today 后端

给「Today」iOS App 用的最小同步后端。当前负责：

- 每日词单：每天的词单稳定快照（默认 15 个词），学完可以继续学更多
- 联网词库：从 GitHub 同步 CET-6 / 雅思词书，新词和例句都来自 6 级 / 雅思级别
- 英文句子：每天的例句计划（默认 5 句），取自当天单词的例句库
- 学习计划：可以按用户调整每天单词/句子目标，词单和句子数量随之变化
- 学习进度：记录今天学过的单词和句子，支持查询今日已学清单
- 运动打卡：记录今天是否完成训练
- 自动打卡：今天至少复习 1 个词 + 完成 1 次运动，就自动点亮当天
- 连续天数：按 `daily_stats.checked_in` 计算
- 昵称修改

技术栈：Python 3.11+、FastAPI、SQLite。单文件数据库，零外部服务。

## 启动

```bash
cd ~/Desktop/conding/Today/backend
uv sync
uv run uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

打开 API 文档：

```bash
open http://localhost:8000/docs
```

首次启动会自动建库，写入 126 个本地 CET-4 / 日常词汇作为离线兜底，然后从网络同步 CET-6 / 雅思词库（约 3,200 个带完整例句的词）。数据库默认在 `backend/data/daily_bloom.db`。

联网词库的同步策略：

- 第一次建库时同步一次，保证打开 App 就能看到 6 级 / 雅思词；
- 之后每 12 小时最多在后台刷新一次，下载失败不影响出词，继续用上一次的缓存；
- 当天的词单仍然是稳定快照，中途刷新词库不会把今天已经安排的词换掉；
- 新词、例句和“继续学习”都优先使用联网词库，本地 126 词只做离线兜底和旧进度复习。

数据来源是 [kajweb/dict](https://github.com/kajweb/dict) 的 `CET6_3` 和 `IELTS_3` 词书（爬取自公开背单词 App 的词书，仓库未声明开源许可证）。本项目只把它作为个人学习用途的临时词库；如果要对外分发，请先确认授权或换成明确许可的词库。

相关环境变量：

```bash
# 关掉所有联网同步（测试或纯离线时）
TODAY_REMOTE_SYNC=0

# 刷新间隔（小时），0 表示每次请求都可能触发后台刷新
TODAY_REMOTE_TTL_HOURS=12

# 单次下载超时（秒）
TODAY_REMOTE_TIMEOUT_SECONDS=8

# 用本地 zip/json 代替网络（目录下放 CET6_3.zip、IELTS_3.zip）
TODAY_WORDS_SOURCE_DIR=/path/to/wordbooks
```

## 跑测试

```bash
cd ~/Desktop/conding/Today/backend
uv run pytest -q
```

## iOS 连接

iOS 默认读取 `Config/Info.plist` 里的：

```xml
<key>TodayAPIBaseURL</key>
<string>http://localhost:8000</string>
```

模拟器和 Mac 共用网络，所以直接启动后端 + App 即可。

真机调试时 `localhost` 指向手机自己，需要改成一个手机能访问的地址：

```bash
# 查 Mac 的局域网 IP
ipconfig getifaddr en0
```

然后把 `TodayAPIBaseURL` 改成 `http://<Mac的局域网IP>:8000`，并确认 Mac 防火墙允许 8000 端口。

也可以用启动参数临时覆盖，不需要改 plist：

```bash
xcrun simctl launch booted com.mengqi.dailybloom --backend-url=http://192.168.1.20:8000
```

生产环境请使用 HTTPS。iOS 的 ATS 默认会拦截明文 HTTP，当前只给 `localhost` 开了本地调试例外。

App 连不上后端时会静默使用本地数据，天气仍会正常更新；重新启动或下拉刷新会再次尝试同步。

## 常用接口

所有 `/api/v1/*` 接口都需要请求头：

```text
X-Device-ID: <设备唯一 ID，至少 8 位>
```

App 首次启动会生成 UUID 并保存在 `UserDefaults`。

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/health` | 健康检查 |
| GET | `/api/v1/today?day=2026-11-09` | 今日词单、句子、当前单词、队列、进度 |
| GET | `/api/v1/today/learned?day=...` | 今天学过的全部单词和句子 |
| GET | `/api/v1/words` | 全部词库 |
| GET | `/api/v1/words/status` | 联网词库状态（词数、上次同步时间、错误） |
| POST | `/api/v1/words/{word_id}/review?day=...` | 记录今天复习了这个词 |
| POST | `/api/v1/sentences/{sentence_id}/learn?day=...` | 记录今天读了这个句子 |
| POST | `/api/v1/workouts/{plan_id}/complete?day=...` | 记录今天完成了训练 |
| POST | `/api/v1/checkins?day=...` | 显式打卡 |
| GET | `/api/v1/me` | 查看自己的昵称 |
| PATCH | `/api/v1/me` | 修改昵称（自动去首尾空格，空昵称会被拒绝） |
| GET | `/api/v1/study-plan` | 查看每天单词/句子目标 |
| PATCH | `/api/v1/study-plan?day=...` | 修改每天目标（单词 5–50，句子 1–20；尽量立即调整当天词单） |

`day` 不传时使用上海时区的今天；App 会主动传本地日期。

`/api/v1/today` 里的 `learn` 结构：

```json
{
  "goal": 15,
  "words": [
    {
      "id": "bloom",
      "spelling": "bloom",
      "...": "其余单词字段",
      "is_reviewed": true,
      "is_new": false,
      "is_reviewed_today": true
    }
  ],
  "learned_count": 1,
  "new_count": 5,
  "review_count": 10,
  "extra_words": [
    {
      "id": "cozy",
      "spelling": "cozy",
      "...": "其余单词字段",
      "is_reviewed": false,
      "is_new": true,
      "is_reviewed_today": false
    }
  ]
}
```

`word` 是词单里第一个未学词，`queue` 是它后面最多 4 个未学词；全部学完时 App 以 `learn` 判断完成态。

`extra_words` 是今日词单之外的全部单词（不限数量），按用户和日期稳定排序，并用 `is_reviewed_today` 标出今天是否已经学过。App 在完成当天的单词目标后用它们“继续学习”，每次取 10 个；全部学完再刷新还能继续拿下一批。

`learn.goal` / `progress.daily_goal` 是今天实际生效的单词目标，默认 15，可在 App 的“学习计划”里修改。设置调低时，如果今天已经学了更多，词单不会缩短到已学数量以下；新目标会从下一次生成词单（通常是明天）完整生效。`PATCH /api/v1/study-plan` 会在尚未学习时立即重生成今天的词单，已经开始时则保留已学词并补足/收缩剩余部分。

`progress.learned_today` 只统计今日词单内的完成数；`progress.learned_total_today` 统计今天实际学过的全部单词（词单 + `extra_words`），App 用它显示“今天已学 N 个单词”。

`/api/v1/today` 里的 `sentences` 结构：

```json
{
  "goal": 5,
  "items": [
    {
      "id": "bloom",
      "word": "bloom",
      "phonetic": "/bluːm/",
      "meaning": "开花；绽放；变得开朗",
      "sentence": "Small habits bloom into big changes.",
      "translation": "小小的习惯，也会长成巨大的改变。",
      "is_learned_today": false
    }
  ],
  "learned_count": 0
}
```

句子按“用户 + 日期”稳定选取当天词库里的例句，默认 5 句，可在“学习计划”里调整；有联网词库时优先从 CET-6 / 雅思词里选。`sentence_id` 就是对应单词的 `id`。调低句子目标时，今天已经读过的句子仍会保留在列表里。`/api/v1/today/learned` 返回 `day`、`words`、`sentences` 三部分，供 App 的“更多”页展示今天学过的全部内容。

### curl 示例

```bash
DEVICE="demo-device-0001"
BASE="http://localhost:8000"
DAY="$(date +%F)"

# 今日数据
curl -s "$BASE/api/v1/today?day=$DAY" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool

# 复习今日单词（把 bloom 换成返回里的 word.id）
curl -s -X POST "$BASE/api/v1/words/bloom/review?day=$DAY" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool

# 读一个句子（把 bloom 换成 sentences.items[].id）
curl -s -X POST "$BASE/api/v1/sentences/bloom/learn?day=$DAY" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool

# 查看 / 修改每天学习目标
curl -s "$BASE/api/v1/study-plan" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool

curl -s -X PATCH "$BASE/api/v1/study-plan?day=$DAY" \
  -H "X-Device-ID: $DEVICE" \
  -H "Content-Type: application/json" \
  -d '{"word_goal":10,"sentence_goal":5}' | python3 -m json.tool

# 今天学过的全部单词和句子
curl -s "$BASE/api/v1/today/learned?day=$DAY" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool

# 完成运动
curl -s -X POST "$BASE/api/v1/workouts/indoor-main/complete?day=$DAY" \
  -H "X-Device-ID: $DEVICE" | python3 -m json.tool
```

## 数据模型

- `users`：设备 ID、昵称、每天单词目标（`word_goal`）、每天句子目标（`sentence_goal`）
- `words`：词库（`source` 区分 `local` 本地种子词和 `remote` 联网 CET-6 / 雅思词）
- `remote_meta`：联网词库的上次同步时间、来源和错误信息
- `reviews`：谁在哪天复习了哪个词（同一词同一天只记一次）
- `sentence_reviews`：谁在哪天读过哪个句子（同一句同一天只记一次）
- `daily_stats`：某人某天的运动完成、打卡状态
- `daily_plans`：每人每天的词单快照（词 ID、顺序、新词/巩固标记）

### 今日词单规则

- 词单按 `用户 + 日期` 生成并落库，同一天刷新、重启、学了一个词之后都不变；第二天重新生成。
- 默认目标 15 词（可按用户设置）：默认 5 个新词（此前从未复习过）+ 10 个巩固词（此前复习过），用 `user_id + day` 的稳定哈希决定同优先级内的顺序。
- 巩固词优先选最久没复习的；新词和巩固词交错排列，除不可避免外不出现连续 3 个同类型。
- 有联网词库时，新词只从 `source='remote'` 的 CET-6 / 雅思词里选；本地 126 词只在没有联网词库时出新生词，仍可作为旧进度的巩固词。
- 巩固词不足用新词补齐，新词不足用巩固词补齐；词库总数不足当天目标时返回 409，不会用重复词凑数。
- 当天已经复习过的词会优先并入词单并标记已学；超过目标时按稳定顺序取前 `goal` 个，学习进度以当天实际词单长度为准。
- `learn.learned_count` 只统计今日词单内已复习的词；`progress.learned_today` 使用同一口径。

## 部署

任何能跑 Python 的地方都可以：

```bash
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000
```

生产环境建议：

1. 用 Nginx / Caddy 反向代理并启用 HTTPS
2. 给 `backend/data/` 挂持久化磁盘
3. 设置 `DAILY_BLOOM_DB` 指向持久化路径
4. 多实例部署时把 SQLite 换成 PostgreSQL
5. 把 `X-Device-ID` 鉴权升级成 Sign in with Apple + 服务端 token

## 当前安全边界

这是个人使用的第一版后端，不是面向公网的完整账号系统：

- `X-Device-ID` 只用于区分设备，不能防止别人伪造
- CORS 允许所有来源
- SQLite 适合单机、低并发

在正式上线或开放给其他人使用之前，需要补上真正的身份认证、限流和审计日志。
