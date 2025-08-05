#!/bin/bash

# 自动恢复脚本 - 容器重启后自动安装和启动服务

echo "🔄 自动恢复系统..."
echo "================================"

# 检查是否需要安装 Node.js
if ! command -v node >/dev/null 2>&1; then
    echo "📦 安装 Node.js..."
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt install -y nodejs
    echo "✅ Node.js 安装完成"
fi

# 检查是否需要安装 Nginx
if ! command -v nginx >/dev/null 2>&1; then
    echo "📦 安装 Nginx..."
    apt update -qq
    apt install -y nginx
    echo "✅ Nginx 安装完成"
fi

# 配置 Nginx
echo "📝 配置 Nginx..."
cat > /etc/nginx/sites-available/party-system << 'EOF'
server {
    listen 80;
    server_name _;
    
    location = / {
        return 301 /home/;
    }
    
    location /home/ {
        alias /root/apps/shared/home/;
        try_files $uri $uri/ /index.html;
        index index.html;
    }
    
    location /party/ {
        proxy_pass http://localhost:3000/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }
    
    location /shared/ {
        root /root/apps;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    
    client_max_body_size 100M;
}
EOF

ln -sf /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# 启动 Nginx
nginx

# 启动应用
if [ -f "/root/apps/app-manager.sh" ]; then
    /root/apps/app-manager.sh start
else
    echo "⚠️  应用管理器不存在，请先运行部署脚本"
fi

echo "✅ 自动恢复完成"