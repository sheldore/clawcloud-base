#!/bin/bash

# 设置自动启动脚本

echo "⚙️  设置自动启动..."

# 创建启动脚本
cat > /root/startup.sh << 'EOF'
#!/bin/bash

# 容器启动时自动运行的脚本

echo "🚀 容器启动，开始自动恢复服务..."

# 等待系统完全启动
sleep 5

# 运行自动恢复脚本
if [ -f "/root/auto-restore.sh" ]; then
    /root/auto-restore.sh
fi

echo "✅ 自动启动完成"
EOF

chmod +x /root/startup.sh

# 添加到 .bashrc，这样每次登录都会检查
echo "" >> /root/.bashrc
echo "# 自动检查和启动服务" >> /root/.bashrc
echo "if [ -f /root/auto-restore.sh ] && ! pgrep nginx >/dev/null; then" >> /root/.bashrc
echo "    echo '🔄 检测到服务未运行，自动启动...'" >> /root/.bashrc
echo "    /root/auto-restore.sh" >> /root/.bashrc
echo "fi" >> /root/.bashrc

echo "✅ 自动启动设置完成"
echo "💡 现在每次容器重启或登录时都会自动恢复服务"