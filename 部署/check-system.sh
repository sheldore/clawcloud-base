#!/bin/bash

echo "🔍 检测系统信息..."
echo "================================"

# 检测系统发行版
if [ -f /etc/os-release ]; then
    echo "📋 系统信息:"
    cat /etc/os-release
    echo ""
fi

# 检测包管理器
echo "📦 可用的包管理器:"
if command -v apt >/dev/null 2>&1; then
    echo "✅ apt (Debian/Ubuntu)"
fi

if command -v yum >/dev/null 2>&1; then
    echo "✅ yum (CentOS/RHEL)"
fi

if command -v dnf >/dev/null 2>&1; then
    echo "✅ dnf (Fedora/CentOS 8+)"
fi

if command -v zypper >/dev/null 2>&1; then
    echo "✅ zypper (openSUSE)"
fi

if command -v pacman >/dev/null 2>&1; then
    echo "✅ pacman (Arch Linux)"
fi

if command -v apk >/dev/null 2>&1; then
    echo "✅ apk (Alpine Linux)"
fi

echo ""
echo "🐧 内核信息:"
uname -a

echo ""
echo "💾 磁盘空间:"
df -h

echo ""
echo "🔧 已安装的服务:"
if command -v node >/dev/null 2>&1; then
    echo "✅ Node.js: $(node --version)"
else
    echo "❌ Node.js 未安装"
fi

if command -v nginx >/dev/null 2>&1; then
    echo "✅ Nginx: $(nginx -v 2>&1)"
else
    echo "❌ Nginx 未安装"
fi

if command -v systemctl >/dev/null 2>&1; then
    echo "✅ systemd 可用"
else
    echo "❌ systemd 不可用"
fi