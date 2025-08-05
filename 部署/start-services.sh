#!/bin/bash

# ClawCloud 服务启动脚本

echo "🚀 启动 ClawCloud 服务..."

# 1. 启动 Nginx
echo "📦 启动 Nginx..."
if ! pgrep nginx >/dev/null; then
    nginx
    if [ $? -eq 0 ]; then
        echo "✅ Nginx 启动成功"
    else
        echo "❌ Nginx 启动失败"
    fi
else
    echo "✅ Nginx 已在运行"
fi

# 2. 启动党员管理系统
echo "📦 启动党员管理系统..."
cd /root/apps/party-system

# 检查是否已在运行
if [ -f "/tmp/party-system.pid" ] && kill -0 $(cat /tmp/party-system.pid) 2>/dev/null; then
    echo "✅ 党员管理系统已在运行"
else
    echo "🚀 启动党员管理系统..."
    nohup node server.js > /root/apps/shared/logs/party-system.log 2>&1 &
    echo $! > /tmp/party-system.pid
    echo "✅ 党员管理系统启动成功"
fi

# 3. 等待服务启动
sleep 3

# 4. 检查服务状态
echo "📊 检查服务状态..."

# 检查 Nginx
if curl -s http://localhost >/dev/null; then
    echo "✅ Nginx 服务正常"
else
    echo "❌ Nginx 服务异常"
fi

# 检查党员管理系统
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ 党员管理系统服务正常"
else
    echo "❌ 党员管理系统服务异常"
    echo "📊 查看日志:"
    tail -5 /root/apps/shared/logs/party-system.log
fi

# 检查代理
if curl -s http://localhost/party/api/health >/dev/null; then
    echo "✅ Nginx 代理正常"
else
    echo "❌ Nginx 代理异常"
fi

echo ""
echo "🎉 服务启动完成！"
echo "================================"
echo "🌐 访问地址:"
echo "  应用导航: http://localhost/home/"
echo "  党员系统: http://localhost/party/"
echo ""
echo "🔧 管理命令:"
echo "  查看状态: app-manager status"
echo "  查看日志: tail -f /root/apps/shared/logs/party-system.log"
echo "  重启服务: ./start-services.sh"