# Today 后端

用 FastAPI 和 SQLite 生成每日词单，记录学习进度、运动和连续打卡天数。

**运行 [Today iOS 版](../README.md) 无需启动后端。** 当前 App 在本地保存进度，不会自动同步到这个服务。

## 在本机启动

准备 Python 3.11+ 和 uv，从仓库根目录运行以下命令。首次安装依赖需要联网，示例使用内置词库。

```sh
cd backend
uv sync --locked
TODAY_REMOTE_SYNC=0 uv run uvicorn app.main:app --host 127.0.0.1 --port 8000
```

打开 [交互式 API 文档](http://127.0.0.1:8000/docs)，或在另一个终端查看今天的单词、例句和进度。

```sh
curl -fsS -H 'X-Device-ID: demo-device-0001' http://127.0.0.1:8000/api/v1/today
```

服务默认把数据写入 `backend/data/daily_bloom.db`。去掉 `TODAY_REMOTE_SYNC=0` 可启用六级和雅思词库同步。

**仅限可信环境。** `X-Device-ID` 只区分设备，任何人都能伪造，且服务允许跨域请求。请勿直接暴露到公网。

在 `backend/` 下运行 `uv run pytest -q` 执行测试。

[接口与配置](REFERENCE.md) · [健康检查](http://127.0.0.1:8000/health)
