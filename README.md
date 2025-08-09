# ClawCloud Base Image

一个功能完整的 ClawCloud 基础 Docker 镜像，包含多种开发工具和服务。

## 🚀 功能特性

### 核心服务
- **DUFS** - 文件管理服务 (端口 5000)，支持密码保护
- **WebSSH** - 网页终端 (端口 8888)
- **SSH** - 传统 SSH 访问 (端口 22)
- **Nginx** - 反向代理和静态文件服务 (端口 80)

### 示例应用
- **Flask Demo** - Python Flask 示例应用 (端口 3001)
- **FastAPI** - Python FastAPI 服务 (端口 3002)
- **仪表板** - 服务状态监控页面

### 开发工具
- Python 3.10+ (pip, Flask, FastAPI, Uvicorn)
- Node.js 18+ (npm, yarn, pnpm)
- Go 1.21.5
- Git, curl, wget, vim, nano
- Supervisor 进程管理

## 🔐 安全配置

### 默认认证信息
- **用户名**: `club`
- **密码**: `123456`

### 服务认证
- **WebSSH**: 需要用户名/密码登录
- **DUFS**: 需要用户名/密码访问文件管理
- **SSH**: 支持密码和密钥认证
- **Sudo**: 需要密码验证

## 📦 使用方法

### 直接运行
```bash
docker run -d \
  --name clawcloud \
  -p 80:80 \
  -p 5000:5000 \
  -p 8888:8888 \
  -p 2222:22 \
  ghcr.io/sheldore/clawcloud-base:latest
```

### 在 ClawCloud 平台部署
1. 使用镜像: `ghcr.io/sheldore/clawcloud-base:latest`
2. 端口配置: `80, 5000, 8888, 22`
3. 挂载目录: `/root`
4. 启用网络访问: `Enable Internet Access`

## 🌐 访问服务

部署后可通过以下方式访问：

- **主页**: `https://your-domain/`
- **Demo 应用**: `https://your-domain/demo/`
- **API 服务**: `https://your-domain/api/`
- **仪表板**: `https://your-domain/dashboard/`
- **文件管理**: `https://your-domain:5000` (需要登录)
- **WebSSH**: `https://your-domain:8888` (需要登录)

## 🛠️ 构建镜像

```bash
# 构建镜像
docker build -f Dockerfile.minimal -t clawcloud-base:latest .

# 运行测试
docker run -d --name test -p 80:80 -p 5000:5000 -p 8888:8888 -p 2222:22 clawcloud-base:latest

# 查看日志
docker logs test
```

## 📁 项目结构

```
├── Dockerfile.minimal          # Docker 构建文件
├── configs/                    # 配置文件目录
│   ├── supervisord-minimal.conf   # Supervisor 配置
│   ├── nginx.conf                  # Nginx 配置
│   ├── index.html                  # 主页
│   ├── dashboard.html              # 仪表板页面
│   ├── demo-app.py                 # Flask 示例应用
│   └── api-main.py                 # FastAPI 服务
└── README.md                   # 项目说明
```

## 🔧 自定义配置

### 修改密码
部署后可通过 WebSSH 或 SSH 连接修改密码：
```bash
# 修改用户密码
sudo passwd club

# 修改 DUFS 认证（需要重启服务）
sudo supervisorctl stop dufs
# 编辑配置文件修改认证信息
sudo supervisorctl start dufs
```

### 添加应用
将你的应用文件放在 `/root/apps/` 目录下，并通过 Supervisor 管理：
```bash
# 添加新的 Supervisor 配置
sudo nano /etc/supervisor/conf.d/myapp.conf
sudo supervisorctl reread
sudo supervisorctl update
```

## 📋 版本历史

- **v3.5-secure**: 修复 DUFS 认证格式，所有服务正常运行
- **v3.4-secure**: 添加密码保护和安全配置
- **v3.0**: 基础功能版本

## 🤝 贡献

欢迎提交 Issue 和 Pull Request 来改进这个项目！

## 📄 许可证

MIT License