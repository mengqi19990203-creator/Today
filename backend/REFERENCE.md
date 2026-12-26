# Today API 参考

[在本机启动](README.md)后，可在 [Swagger UI](http://127.0.0.1:8000/docs) 查看完整请求和响应。

除 `GET /health` 外，下表中的路径都以 `/api/v1` 开头。请求头 `X-Device-ID` 去掉首尾空白后至少需要 8 个字符。支持 `day` 的接口接受 `YYYY-MM-DD`，省略时取上海时区的当天。

| 方法 | 路径 | 用途 |
| --- | --- | --- |
| GET | `/today` | 当天的词单、例句和进度 |
| GET | `/today/learned` | 当天学过的全部单词和句子 |
| GET | `/words`、`/words/status` | 查看词库、同步状态 |
| POST | `/words/{word_id}/review` | 记录复习，同一天同一个词只计一次 |
| POST | `/sentences/{sentence_id}/learn` | 记录已读例句，ID 取自 `sentences.items` |
| POST | `/workouts/{plan_id}/complete` | 记录训练，可传 `{"minutes":20}` |
| GET | `/workouts` | 运动历史，`limit` 默认为 21，范围 1–60 |
| POST | `/checkins` | 手动打卡 |
| GET、PATCH | `/me` | 查看或修改昵称 `display_name` |
| GET、PATCH | `/study-plan` | 查看或调整每日目标，单词 5–50 个，句子 1–20 句 |

## 调整每日目标

使用和查询词单时相同的设备 ID。下例把目标改为每天 10 个单词、5 个句子。

```sh
curl -fsS -X PATCH http://127.0.0.1:8000/api/v1/study-plan \
  -H 'X-Device-ID: demo-device-0001' \
  -H 'Content-Type: application/json' \
  -d '{"word_goal":10,"sentence_goal":5}'
```

- 每天的词单按设备保存。刷新词库不会替换当天的安排，调低目标也会保留已学内容。
- `progress.learned_today` 只统计当天词单，`progress.learned_total_today` 还包括额外学习的单词。
- 当天复习至少一个词并完成一次运动后自动打卡。训练 ID 可用 `indoor-main`、`outdoor-walk`、`neck`、`core`、`sleep`。

## 环境变量

| 变量 | 默认值 | 用途 |
| --- | --- | --- |
| `DAILY_BLOOM_DB` | `backend/data/daily_bloom.db` | SQLite 文件位置，部署时指向持久化目录中的文件 |
| `DAILY_GOAL`、`SENTENCE_GOAL` | `15`、`5` | 新设备每天的单词和句子目标 |
| `TODAY_REMOTE_SYNC` | `1` | 设为 `0` 关闭词库同步 |
| `TODAY_REMOTE_TTL_HOURS` | `12` | 词库刷新间隔，单位为小时 |
| `TODAY_REMOTE_TIMEOUT_SECONDS` | `8` | 单次下载超时，单位为秒 |
| `TODAY_WORDS_SOURCE_DIR` | 未设置 | 开启同步时优先读取本地目录中的 `CET6_3` 和 `IELTS_3` 文件，支持 ZIP、JSON 和 JSONL |

在线词库来源为 [kajweb/dict](https://github.com/kajweb/dict)。同步失败时沿用本地词库。对外分发前请先确认词库授权。
