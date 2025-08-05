# ClawCloud Multi-Apps Container

🌐 **A comprehensive multi-application container environment designed for ClawCloud platform**

[![Docker](https://img.shields.io/badge/Docker-Ready-blue)](https://www.docker.com/)
[![Python](https://img.shields.io/badge/Python-3.10+-green)](https://www.python.org/)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)

## 🎯 Overview

This project provides a complete multi-application container environment with modern Python tools and multiple useful applications, specifically optimized for ClawCloud deployment.

## 🚀 Features

### Core Components
- ✅ **Modern Python Environment** - Built-in `uv` and `uvx` package managers
- ✅ **WebSSH Terminal** - Web-based SSH access (Port 8888)
- ✅ **DUFS File Manager** - Web-based file upload/download (Port 5000)
- ✅ **Supervisord Management** - Process management and monitoring
- ✅ **Essential Tools** - vim, ping, ifconfig, and more

### Applications
- 🏛️ **Party Management System** (Port 3000) - Complete member management
- 📊 **Application Dashboard** (Port 9000) - Unified management interface
- 🌐 **WebSSH Terminal** (Port 8888) - Secure web terminal
- 📁 **File Management** (Port 5000) - Upload/download interface

## 📦 Quick Start

### Option 1: Docker Deployment
```bash
# Clone the repository
git clone https://github.com/sheldore/clawcloud-multi-apps.git
cd clawcloud-multi-apps

# Build and run
chmod +x deploy-multi-apps.sh
./deploy-multi-apps.sh
```

### Option 2: ClawCloud Deployment
```bash
# In ClawCloud WebSSH terminal
git clone https://github.com/sheldore/clawcloud-multi-apps.git
cd clawcloud-multi-apps

# Deploy to ClawCloud
chmod +x clawcloud-deploy.sh
./clawcloud-deploy.sh
```

## 🌐 Access URLs

After deployment, access your applications at:

| Application | Port | URL |
|-------------|------|-----|
| 📊 Management Dashboard | 9000 | `http://your-host:9000` |
| 🏛️ Party Management | 3000 | `http://your-host:3000` |
| 🌐 WebSSH Terminal | 8888 | `http://your-host:8888` |
| 📁 File Manager | 5000 | `http://your-host:5000` |

## 📁 Project Structure

```
clawcloud-multi-apps/
├── 📄 Dockerfile                 # Container build configuration
├── 📄 docker-compose.yml         # Docker Compose setup
├── 📄 deploy-multi-apps.sh       # Quick deployment script
├── 📄 clawcloud-deploy.sh        # ClawCloud specific deployment
├── 📁 club/                      # Application files
│   ├── 📁 bin/                   # Binary tools (uv, uvx)
│   ├── 📁 configs/               # Configuration files
│   └── 📄 entrypoint.sh          # Container entry point
├── 📄 README.md                  # This file
└── 📄 .gitignore                 # Git ignore rules
```

## 🔧 Configuration

### Default Credentials
- **User**: `club`
- **Password**: `123456`
- **DUFS Auth**: `admin:admin123`

### Port Configuration
The container exposes the following ports:
- `3000` - Party Management System
- `5000` - DUFS File Manager
- `8888` - WebSSH Terminal
- `9000` - Application Dashboard

### Data Persistence
- Application data: `/root/data/`
- Logs: `/root/logs/`
- Configuration: `/root/supervisord/`

## 🛠️ Development

### Adding New Applications

1. Create your application in `/root/apps/`
2. Add supervisord configuration:
```ini
[program:your-app]
command=python3 /root/apps/your-app.py
directory=/root/apps
autostart=true
autorestart=true
stderr_logfile=/root/logs/your-app.err.log
stdout_logfile=/root/logs/your-app.out.log
user=root
```

3. Restart supervisord:
```bash
supervisorctl reread
supervisorctl update
```

### Building Custom Image

```bash
# Build with custom tag
docker build -t your-registry/clawcloud-multi-apps:latest .

# Push to registry
docker push your-registry/clawcloud-multi-apps:latest
```

## 🌐 ClawCloud Deployment Guide

### Step 1: Prepare Environment
1. Create new ClawCloud application
2. Configure port mappings: `3000, 5000, 8888, 9000`
3. Mount `/root` directory for data persistence
4. Enable internet access

### Step 2: Deploy Application
```bash
# In ClawCloud WebSSH
git clone https://github.com/sheldore/clawcloud-multi-apps.git
cd clawcloud-multi-apps
./clawcloud-deploy.sh
```

### Step 3: Access Applications
Use your ClawCloud public URLs:
- `https://your-app.clawcloudrun.com:9000` - Dashboard
- `https://your-app.clawcloudrun.com:3000` - Party Management
- `https://your-app.clawcloudrun.com:8888` - WebSSH
- `https://your-app.clawcloudrun.com:5000` - File Manager

## 📊 Monitoring

### Check Service Status
```bash
supervisorctl status
```

### View Logs
```bash
# All logs
tail -f /root/logs/*.log

# Specific service
tail -f /root/logs/party-system.out.log
```

### Restart Services
```bash
# Restart specific service
supervisorctl restart party-system

# Restart all services
supervisorctl restart all
```

## 🔒 Security

### Change Default Passwords
```bash
# Change user password
passwd club

# Update DUFS authentication
# Edit /root/supervisord/supervisord.conf
# Modify the dufs command line
```

### Firewall Configuration
Configure your firewall to only allow necessary ports and implement proper access controls.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🆘 Support

- 📧 **Issues**: [GitHub Issues](https://github.com/sheldore/clawcloud-multi-apps/issues)
- 📖 **Documentation**: [Wiki](https://github.com/sheldore/clawcloud-multi-apps/wiki)
- 💬 **Discussions**: [GitHub Discussions](https://github.com/sheldore/clawcloud-multi-apps/discussions)

## 🙏 Acknowledgments

- [ClawCloud](https://clawcloud.com) - Cloud platform
- [uv](https://github.com/astral-sh/uv) - Modern Python package manager
- [WebSSH](https://github.com/huashengdun/webssh) - Web-based SSH client
- [DUFS](https://github.com/sigoden/dufs) - File server
- [Supervisord](http://supervisord.org/) - Process control system

---

⭐ **Star this repository if you find it helpful!**