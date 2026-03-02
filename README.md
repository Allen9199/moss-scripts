# Moss Scripts

自动化脚本集合，用于每日 AI 资讯播客生成和推送。

## 脚本列表

| 脚本 | 说明 |
|------|------|
| `daily-content.sh` | 每日 AI 资讯播客生成（主脚本） |
| `send-to-feishu.sh` | 飞书消息推送 |
| `upload-image.sh` | 图片上传工具 |
| `content-factory.md` | 内容工厂配置文档 |

## 使用方式

```bash
# 运行每日播客
bash daily-content.sh
```

## 自动任务

- 每天 8:00 (北京时间) 自动生成并推送播客
- 每天 1:00 (北京时间) 自动同步脚本到 GitHub
