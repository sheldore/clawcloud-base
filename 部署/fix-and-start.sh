#!/bin/bash

# ClawCloud 修复和启动脚本

echo "🔧 开始修复和启动服务..."
echo "================================"

# 1. 检查和修复 Nginx
echo "📦 检查 Nginx..."
if ! command -v nginx >/dev/null 2>&1; then
    echo "❌ Nginx 未找到，重新安装..."
    apt update -qq
    apt install -y nginx
    
    if command -v nginx >/dev/null 2>&1; then
        echo "✅ Nginx 安装成功"
    else
        echo "❌ Nginx 安装失败，尝试其他方法..."
        # 尝试查找已安装的 nginx
        NGINX_PATH=$(find /usr -name nginx 2>/dev/null | head -1)
        if [ -n "$NGINX_PATH" ]; then
            echo "✅ 找到 Nginx: $NGINX_PATH"
            ln -sf "$NGINX_PATH" /usr/local/bin/nginx
        else
            echo "❌ 无法找到 Nginx，将跳过 Nginx 配置"
        fi
    fi
else
    echo "✅ Nginx 已安装"
fi

# 2. 检查和修复应用管理器
echo "📦 检查应用管理器..."
if [ -f "/root/apps/app-manager.sh" ]; then
    echo "✅ 应用管理器脚本存在"
    chmod +x /root/apps/app-manager.sh
    
    # 创建全局链接
    ln -sf /root/apps/app-manager.sh /usr/local/bin/app-manager
    echo "✅ 全局链接已创建"
else
    echo "❌ 应用管理器脚本不存在，重新创建..."
    
    # 重新创建应用管理器
    mkdir -p /root/apps
    cat > /root/apps/app-manager.sh << 'MANAGER_EOF'
#!/bin/bash

# 简化的应用管理器

APP_DIR="/root/apps"
LOG_DIR="/root/apps/shared/logs"

show_usage() {
    echo "用法: $0 {start|stop|restart|status|list} [app_name]"
    echo ""
    echo "可用应用:"
    echo "  party-system    - 党员管理系统 (端口 3000)"
}

start_app() {
    local app_name=$1
    local port=3000
    
    if [ "$app_name" != "party-system" ]; then
        echo "❌ 未知应用: $app_name"
        return 1
    fi
    
    local pid_file="/tmp/${app_name}.pid"
    
    if [ -f "$pid_file" ] && kill -0 $(cat $pid_file) 2>/dev/null; then
        echo "✅ $app_name 已在运行"
        return 0
    fi
    
    if [ -f "$APP_DIR/$app_name/server.js" ]; then
        echo "🚀 启动 $app_name (端口 $port)..."
        cd "$APP_DIR/$app_name"
        mkdir -p "$LOG_DIR"
        nohup node server.js > "$LOG_DIR/${app_name}.log" 2>&1 &
        echo $! > "$pid_file"
        echo "✅ $app_name 启动成功"
    else
        echo "❌ $app_name 应用文件不存在"
        echo "📁 检查目录: $APP_DIR/$app_name/"
        return 1
    fi
}

stop_app() {
    local app_name=$1
    local pid_file="/tmp/${app_name}.pid"
    
    if [ -f "$pid_file" ]; then
        local pid=$(cat $pid_file)
        if kill -0 $pid 2>/dev/null; then
            echo "🛑 停止 $app_name..."
            kill $pid
            rm -f "$pid_file"
            echo "✅ $app_name 已停止"
        else
            echo "⚠️  $app_name 进程不存在，清理PID文件"
            rm -f "$pid_file"
        fi
    else
        echo "⚠️  $app_name 未运行"
    fi
}

show_status() {
    echo "📊 应用状态:"
    echo "================================"
    
    local app="party-system"
    local pid_file="/tmp/${app}.pid"
    if [ -f "$pid_file" ] && kill -0 $(cat $pid_file) 2>/dev/null; then
        local pid=$(cat $pid_file)
        echo "✅ $app: 运行中 (PID: $pid)"
    else
        echo "❌ $app: 已停止"
    fi
    
    echo ""
    echo "🌐 Nginx状态:"
    if pgrep nginx >/dev/null; then
        echo "✅ Nginx: 运行中"
    else
        echo "❌ Nginx: 已停止"
    fi
    
    echo ""
    echo "🔗 访问地址:"
    echo "  WebSSH: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
    echo "  文件服务: https://pbphpdvftyh.us-east-1.clawcloudrun.com"
    if command -v nginx >/dev/null 2>&1 && pgrep nginx >/dev/null; then
        echo "  应用导航: http://localhost/home/"
        echo "  党员系统: http://localhost/party/"
    else
        echo "  党员系统: http://localhost:3000 (直接访问)"
    fi
    
    echo ""
    echo "📁 应用目录: $APP_DIR"
    echo "📊 日志目录: $LOG_DIR"
}

case "$1" in
    start)
        if [ -z "$2" ]; then
            echo "🚀 启动党员管理系统..."
            start_app "party-system"
        else
            start_app $2
        fi
        ;;
    stop)
        if [ -z "$2" ]; then
            echo "🛑 停止党员管理系统..."
            stop_app "party-system"
        else
            stop_app $2
        fi
        ;;
    restart)
        if [ -z "$2" ]; then
            echo "🔄 重启党员管理系统..."
            stop_app "party-system"
            sleep 2
            start_app "party-system"
        else
            stop_app $2
            sleep 1
            start_app $2
        fi
        ;;
    status)
        show_status
        ;;
    list)
        echo "📋 已安装的应用:"
        if [ -d "$APP_DIR/party-system" ]; then
            echo "✅ party-system"
        else
            echo "❌ party-system (未安装)"
        fi
        ;;
    *)
        show_usage
        exit 1
        ;;
esac
MANAGER_EOF

    chmod +x /root/apps/app-manager.sh
    ln -sf /root/apps/app-manager.sh /usr/local/bin/app-manager
    echo "✅ 应用管理器重新创建完成"
fi

# 3. 检查应用目录和文件
echo "📁 检查应用目录..."
if [ ! -d "/root/apps/party-system" ]; then
    echo "❌ 党员管理系统目录不存在，需要重新部署"
    echo "请运行: ./clawcloud-flexible-deploy.sh"
    exit 1
fi

if [ ! -f "/root/apps/party-system/server.js" ]; then
    echo "❌ 党员管理系统服务器文件不存在"
    echo "请运行: ./clawcloud-flexible-deploy.sh"
    exit 1
fi

echo "✅ 应用文件检查完成"

# 4. 启动服务
echo "🚀 启动服务..."

# 启动 Nginx（如果可用）
if command -v nginx >/dev/null 2>&1; then
    if ! pgrep nginx >/dev/null; then
        echo "📦 启动 Nginx..."
        nginx
        if [ $? -eq 0 ]; then
            echo "✅ Nginx 启动成功"
        else
            echo "❌ Nginx 启动失败"
        fi
    else
        echo "✅ Nginx 已在运行"
    fi
else
    echo "⚠️  Nginx 不可用，将直接访问应用"
fi

# 启动党员管理系统
echo "📦 启动党员管理系统..."
app-manager start

# 5. 等待并检查服务状态
sleep 3
echo ""
echo "📊 服务状态检查..."
app-manager status

# 6. 测试访问
echo ""
echo "🔍 测试服务访问..."

# 测试直接访问
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ 党员管理系统直接访问正常"
else
    echo "❌ 党员管理系统直接访问失败"
    echo "📊 查看日志:"
    tail -5 /root/apps/shared/logs/party-system.log 2>/dev/null || echo "日志文件不存在"
fi

# 测试代理访问（如果 Nginx 可用）
if command -v nginx >/dev/null 2>&1 && pgrep nginx >/dev/null; then
    if curl -s http://localhost/party/api/health >/dev/null; then
        echo "✅ Nginx 代理访问正常"
    else
        echo "❌ Nginx 代理访问失败"
    fi
fi

echo ""
echo "🎉 修复和启动完成！"
echo "================================"
echo "🌐 访问方式:"
if command -v nginx >/dev/null 2>&1 && pgrep nginx >/dev/null; then
    echo "  推荐: http://localhost/party/ (通过 Nginx 代理)"
    echo "  备用: http://localhost:3000 (直接访问)"
else
    echo "  直接访问: http://localhost:3000"
fi
echo ""
echo "🔧 管理命令:"
echo "  查看状态: app-manager status"
echo "  重启应用: app-manager restart"
echo "  查看日志: tail -f /root/apps/shared/logs/party-system.log"