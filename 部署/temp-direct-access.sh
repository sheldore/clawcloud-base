#!/bin/bash

# 临时解决方案 - 让党员管理系统直接在80端口运行

echo "🔧 配置临时直接访问..."

# 停止当前运行的应用
if [ -f "/var/run/party-system.pid" ]; then
    kill $(cat /var/run/party-system.pid) 2>/dev/null || true
    rm -f /var/run/party-system.pid
fi

# 修改党员管理系统端口为80
cd /var/www/party-system

# 备份原始server.js
cp server.js server.js.backup

# 修改端口配置
sed -i 's/const PORT = process.env.PORT || 3000;/const PORT = process.env.PORT || 80;/' server.js

echo "🚀 在80端口启动党员管理系统..."

# 在80端口启动（需要root权限）
nohup node server.js > /var/log/party-system.log 2>&1 &
echo $! > /var/run/party-system.pid

sleep 3

# 检查是否启动成功
if curl -s http://localhost/api/health >/dev/null; then
    echo "✅ 党员管理系统在80端口启动成功"
    echo "📍 访问地址: http://111.67.195.31"
    echo "📊 查看日志: tail -f /var/log/party-system.log"
else
    echo "❌ 启动失败，查看日志:"
    tail -10 /var/log/party-system.log
fi

echo ""
echo "💡 注意: 这是临时方案"
echo "   安装Nginx后请运行: ./multi-app-setup.sh"