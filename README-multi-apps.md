# ClawCloud 多应用容器环境

## 🎯 项目概述

这是一个为 ClawCloud 平台设计的多应用容器环境，集成了现代 Python 开发工具和多个实用应用。

## 🚀 核心功能

### 1. 自定义 uv Python 环境
- ✅ 内置 `uv` 和 `uvx` 现代 Python 包管理器
- ✅ 支持虚拟环境管理
- ✅ 快速包安装和依赖解析

### 2. WebSSH 自启动
- ✅ 容器启动后自动运行 WebSSH (端口 8888)
- ✅ 网页版终端，安全便捷
- ✅ 支持多用户连接

### 3. DUFS 文件上传
- ✅ 集成 dufs 文件服务 (端口 5000)
- ✅ 网页版文件上传/下载
- ✅ 支持认证和权限控制

### 4. Supervisord 管理
- ✅ 统一管理所有服务进程
- ✅ 自动重启和监控
- ✅ 日志管理和状态监控

### 5. 常用工具
- ✅ vim 编辑器
- ✅ ping 网络工具
- ✅ ifconfig 网络配置
- ✅ 其他常用命令行工具

## 📦 应用列表

| 应用名称 | 端口 | 功能描述 | 访问地址 |
|---------|------|----------|----------|
| 应用管理中心 | 9000 | 统一管理所有应用 | http://localhost:9000 |
| 党员管理系统 | 3000 | 党员信息管理 | http://localhost:3000 |
| WebSSH 终端 | 8888 | 网页版SSH终端 | http://localhost:8888 |
| DUFS 文件管理 | 5000 | 文件上传下载 | http://localhost:5000 |

## 🛠️ 快速开始

### 1. 构建镜像
```bash
docker build -t clawcloud-multi-apps .
```

### 2. 运行容器
```bash
docker run -d \
  --name clawcloud-apps \
  -p 3000:3000 \
  -p 5000:5000 \
  -p 8888:8888 \
  -p 9000:9000 \
  -v $(pwd)/data:/root/data \
  clawcloud-multi-apps
```

### 3. 或使用部署脚本
```bash
chmod +x deploy-multi-apps.sh
./deploy-multi-apps.sh
```

## 📁 目录结构

```
.
├── Dockerfile                 # Docker 镜像构建文件
├── club/
│   ├── bin/
│   │   ├── uv                # UV 包管理器
│   │   └── uvx               # UVX 包执行器
│   ├── configs/
│   │   └── supervisord.conf  # Supervisord 配置
│   └── entrypoint.sh         # 容器入口脚本
├── deploy-multi-apps.sh      # 快速部署脚本
└── README-multi-apps.md      # 项目说明文档
```

## 🔧 配置说明

### Supervisord 配置
所有服务通过 supervisord 管理，配置文件位于 `/root/supervisord/supervisord.conf`

### 数据持久化
- 应用数据保存在 `/root/data/` 目录
- 日志文件保存在 `/root/logs/` 目录
- 通过 Docker 卷挂载实现数据持久化

### 用户配置
- 默认用户: `club`
- 默认密码: `123456`
- 具有 sudo 权限

## 🌐 ClawCloud 部署

### 1. 上传镜像到 ClawCloud
```bash
# 标记镜像
docker tag clawcloud-multi-apps your-registry/clawcloud-multi-apps

# 推送镜像
docker push your-registry/clawcloud-multi-apps
```

### 2. 在 ClawCloud 中配置
- **镜像**: `your-registry/clawcloud-multi-apps`
- **端口映射**: 3000, 5000, 8888, 9000
- **存储挂载**: `/root` 目录
- **资源配置**: 根据需求调整 CPU 和内存

## 🔄 添加新应用

### 1. 创建应用文件
在 `/root/apps/` 目录下创建新的 Python 应用文件

### 2. 更新 Supervisord 配置
在 `supervisord.conf` 中添加新的程序配置：

```ini
[program:new-app]
command=python3 /root/apps/new-app.py
directory=/root/apps
autostart=true
autorestart=true
stderr_logfile=/root/logs/new-app.err.log
stdout_logfile=/root/logs/new-app.out.log
user=root
priority=500
```

### 3. 重启服务
```bash
supervisorctl reread
supervisorctl update
supervisorctl start new-app
```

## 📊 监控和管理

### 查看服务状态
```bash
supervisorctl status
```

### 重启服务
```bash
supervisorctl restart <service-name>
```

### 查看日志
```bash
tail -f /root/logs/<service-name>.out.log
```

## 🛡️ 安全配置

### 修改默认密码
```bash
# 修改 club 用户密码
passwd club

# 修改 dufs 认证密码
# 编辑 supervisord.conf 中的 dufs 配置
```

### 防火墙配置
根据需要配置防火墙规则，只开放必要的端口。

## 🤝 贡献指南

1. Fork 项目
2. 创建功能分支
3. 提交更改
4. 推送到分支
5. 创建 Pull Request

## 📄 许可证

MIT License

## 📞 支持

如有问题，请提交 Issue 或联系维护者。