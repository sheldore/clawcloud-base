#!/bin/bash

# 安装便携版 Nginx 到持久化目录

echo "📦 安装便携版 Nginx..."

NGINX_DIR="/root/nginx"
NGINX_VERSION="1.24.0"

# 创建 Nginx 目录
mkdir -p $NGINX_DIR/{conf,logs,html,temp}

# 下载预编译的 Nginx
cd /tmp
echo "⬇️  下载 Nginx..."
wget -q http://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz

if [ ! -f "nginx-${NGINX_VERSION}.tar.gz" ]; then
    echo "❌ 下载失败，尝试其他方法..."
    
    # 尝试从系统安装然后复制
    apt update -qq
    apt install -y nginx
    
    # 复制 nginx 二进制文件到持久化目录
    cp /usr/sbin/nginx $NGINX_DIR/nginx
    cp -r /etc/nginx/* $NGINX_DIR/conf/
    
    echo "✅ 从系统复制 Nginx 完成"
else
    echo "✅ 下载完成，解压安装..."
    tar -xzf nginx-${NGINX_VERSION}.tar.gz
    
    # 这里需要编译，比较复杂，我们用系统方法
    apt update -qq
    apt install -y nginx
    cp /usr/sbin/nginx $NGINX_DIR/nginx
    cp -r /etc/nginx/* $NGINX_DIR/conf/
fi

# 创建 Nginx 配置
cat > $NGINX_DIR/conf/nginx.conf << 'EOF'
worker_processes auto;
error_log /root/nginx/logs/error.log;
pid /root/nginx/logs/nginx.pid;

events {
    worker_connections 1024;
}

http {
    include       mime.types;
    default_type  application/octet-stream;
    
    access_log /root/nginx/logs/access.log;
    
    sendfile on;
    keepalive_timeout 65;
    
    server {
        listen 80;
        server_name _;
        
        # 应用导航主页
        location = / {
            return 301 /home/;
        }
        
        location /home/ {
            alias /root/apps/shared/home/;
            try_files $uri $uri/ /index.html;
            index index.html;
        }
        
        # 党员管理系统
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
        
        # 共享静态资源
        location /shared/ {
            root /root/apps;
            expires 30d;
            add_header Cache-Control "public, immutable";
        }
        
        client_max_body_size 100M;
        
        add_header X-Frame-Options "SAMEORIGIN" always;
        add_header X-XSS-Protection "1; mode=block" always;
        add_header X-Content-Type-Options "nosniff" always;
    }
}
EOF

# 创建启动脚本
cat > $NGINX_DIR/start-nginx.sh << 'EOF'
#!/bin/bash

NGINX_DIR="/root/nginx"

# 创建必要的目录
mkdir -p $NGINX_DIR/{logs,temp}

# 启动 Nginx
$NGINX_DIR/nginx -c $NGINX_DIR/conf/nginx.conf

if [ $? -eq 0 ]; then
    echo "✅ Nginx 启动成功"
else
    echo "❌ Nginx 启动失败"
fi
EOF

chmod +x $NGINX_DIR/start-nginx.sh

# 创建停止脚本
cat > $NGINX_DIR/stop-nginx.sh << 'EOF'
#!/bin/bash

NGINX_DIR="/root/nginx"

if [ -f "$NGINX_DIR/logs/nginx.pid" ]; then
    kill $(cat $NGINX_DIR/logs/nginx.pid)
    echo "✅ Nginx 已停止"
else
    echo "⚠️  Nginx 未运行"
fi
EOF

chmod +x $NGINX_DIR/stop-nginx.sh

# 创建全局链接
ln -sf $NGINX_DIR/nginx /usr/local/bin/nginx
ln -sf $NGINX_DIR/start-nginx.sh /usr/local/bin/start-nginx
ln -sf $NGINX_DIR/stop-nginx.sh /usr/local/bin/stop-nginx

echo "✅ 便携版 Nginx 安装完成"
echo "📍 安装位置: $NGINX_DIR"
echo "🚀 启动命令: start-nginx"
echo "🛑 停止命令: stop-nginx"