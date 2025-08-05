#!/bin/bash

# 步骤7：设置自动启动

echo "🚀 步骤7：设置自动启动"
echo "====================="

# 创建启动脚本
echo "📝 创建启动脚本..."
cat > /root/start-party.sh << 'EOF'
#!/bin/bash

echo "⚡ 启动党员管理系统..."

# 检查 Node.js
if ! command -v node >/dev/null 2>&1; then
    echo "📦 安装 Node.js..."
    apt update -qq && apt install -y nodejs npm
fi

# 进入应用目录
cd /root/apps/party-system

# 检查依赖
if [ ! -d "node_modules" ]; then
    echo "📦 安装依赖..."
    npm install --production --silent
fi

# 启动应用
echo "🚀 启动应用..."
nohup node server.js > /root/logs/app.log 2>&1 &
echo $! > /tmp/party.pid

echo "✅ 启动完成"
echo "📍 访问地址: http://localhost:3000"
EOF

chmod +x /root/start-party.sh

# 创建管理脚本
echo "📝 创建管理脚本..."
cat > /root/party-manage.sh << 'EOF'
#!/bin/bash

case "$1" in
    start)
        echo "🚀 启动服务..."
        /root/start-party.sh
        ;;
    stop)
        echo "🛑 停止服务..."
        if [ -f "/tmp/party.pid" ]; then
            kill $(cat /tmp/party.pid) 2>/dev/null
            rm -f /tmp/party.pid
            echo "✅ 服务已停止"
        else
            echo "⚠️  服务未运行"
        fi
        ;;
    restart)
        $0 stop
        sleep 2
        $0 start
        ;;
    status)
        if [ -f "/tmp/party.pid" ] && kill -0 $(cat /tmp/party.pid) 2>/dev/null; then
            echo "✅ 服务运行中 (PID: $(cat /tmp/party.pid))"
        else
            echo "❌ 服务已停止"
        fi
        ;;
    *)
        echo "用法: $0 {start|stop|restart|status}"
        echo ""
        echo "快速命令:"
        echo "  启动: /root/party-manage.sh start"
        echo "  状态: /root/party-manage.sh status"
        ;;
esac
EOF

chmod +x /root/party-manage.sh

# 添加到 .bashrc（简化版）
echo "⚙️  设置自动启动..."
if ! grep -q "start-party.sh" /root/.bashrc; then
    echo "" >> /root/.bashrc
    echo "# 党员管理系统自动启动" >> /root/.bashrc
    echo "if [ -f /root/start-party.sh ] && [ ! -f /tmp/party.pid ]; then" >> /root/.bashrc
    echo "    echo '🚀 自动启动党员管理系统...'" >> /root/.bashrc
    echo "    /root/start-party.sh" >> /root/.bashrc
    echo "fi" >> /root/.bashrc
fi

echo "✅ 自动启动设置完成"
echo "🎯 最后一步：运行 ./step8-start.sh"