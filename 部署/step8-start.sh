#!/bin/bash

# 步骤8：启动系统

echo "🚀 步骤8：启动系统"
echo "=================="

echo "🎉 开始启动党员管理系统..."

# 启动服务
/root/start-party.sh

# 等待启动
echo "⏳ 等待服务启动..."
sleep 5

# 检查状态
echo "📊 检查服务状态..."
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ 系统启动成功！"
    echo ""
    echo "🌐 访问地址: http://localhost:3000"
    echo "🔧 管理命令: /root/party-manage.sh {start|stop|status}"
    echo ""
    echo "🧪 测试重启恢复:"
    echo "  1. 重启容器"
    echo "  2. 重新登录"
    echo "  3. 系统自动启动"
    echo "  4. 直接访问应用"
    echo ""
    echo "🎉 部署完成！"
else
    echo "⚠️  系统可能还在启动中..."
    echo "📊 查看日志: tail -f /root/logs/app.log"
    echo "🔧 手动启动: /root/party-manage.sh start"
fi