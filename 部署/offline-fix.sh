#!/bin/bash

# 离线修复脚本 - 解决网络问题

echo "🔧 开始离线修复..."

# 1. 修复DNS
echo "🌐 修复DNS设置..."
echo "nameserver 8.8.8.8" > /etc/resolv.conf
echo "nameserver 114.114.114.114" >> /etc/resolv.conf
echo "nameserver 223.5.5.5" >> /etc/resolv.conf

# 2. 更换为国内镜像源
echo "📦 更换软件源..."
cp /etc/apt/sources.list /etc/apt/sources.list.backup 2>/dev/null || true

cat > /etc/apt/sources.list << 'EOF'
deb http://mirrors.aliyun.com/ubuntu/ hirsute main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-security main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-updates main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-backports main restricted universe multiverse
EOF

# 3. 测试网络连接
echo "🔍 测试网络连接..."
if ping -c 3 mirrors.aliyun.com >/dev/null 2>&1; then
    echo "✅ 网络连接正常"
    
    # 更新软件源
    echo "📦 更新软件源..."
    apt update
    
    # 安装Node.js和Nginx
    echo "📦 安装Node.js和Nginx..."
    apt install -y nodejs npm nginx
    
    # 验证安装
    if command -v node >/dev/null && command -v nginx >/dev/null; then
        echo "✅ Node.js 和 Nginx 安装成功"
        echo "📍 Node.js 版本: $(node --version)"
        echo "📍 Nginx 版本: $(nginx -v 2>&1)"
        
        # 重新启动服务
        echo "🚀 启动服务..."
        cd /var/www/party-system
        
        # 安装npm依赖
        if [ -f "package.json" ]; then
            npm install --production --no-optional
        fi
        
        # 启动Nginx
        nginx
        
        # 启动Node.js应用
        nohup node server.js > /var/log/party-system.log 2>&1 &
        echo $! > /var/run/party-system.pid
        
        sleep 3
        
        # 检查服务状态
        if curl -s http://localhost:3000/api/health >/dev/null; then
            echo "✅ Node.js 应用运行正常"
        else
            echo "❌ Node.js 应用启动失败"
        fi
        
        if curl -s http://localhost >/dev/null; then
            echo "✅ Nginx 服务运行正常"
        else
            echo "❌ Nginx 服务启动失败"
        fi
        
        echo ""
        echo "🎉 修复完成！"
        echo "📍 访问地址: http://111.67.195.31"
        
    else
        echo "❌ 安装失败，尝试其他方法..."
        
        # 尝试使用snap安装Node.js
        echo "📦 尝试使用snap安装Node.js..."
        if command -v snap >/dev/null; then
            snap install node --classic
            ln -sf /snap/bin/node /usr/bin/node
            ln -sf /snap/bin/npm /usr/bin/npm
        fi
    fi
    
else
    echo "❌ 网络连接失败"
    echo "💡 建议检查网络设置或联系管理员"
fi

echo "✅ 修复脚本执行完成"