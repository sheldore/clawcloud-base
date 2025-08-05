#!/bin/bash

# 高级网络修复脚本

echo "🔧 开始高级网络修复..."

# 1. 检查网络连接
echo "🌐 检查网络连接..."
if ping -c 3 8.8.8.8 >/dev/null 2>&1; then
    echo "✅ 网络连接正常"
else
    echo "❌ 网络连接异常，尝试修复..."
    
    # 重启网络服务
    systemctl restart systemd-networkd 2>/dev/null || true
    systemctl restart networking 2>/dev/null || true
    
    # 刷新DNS
    systemctl restart systemd-resolved 2>/dev/null || true
fi

# 2. 修复DNS设置
echo "🔧 修复DNS设置..."
cat > /etc/resolv.conf << 'EOF'
nameserver 8.8.8.8
nameserver 8.8.4.4
nameserver 114.114.114.114
nameserver 223.5.5.5
EOF

# 3. 尝试多个镜像源
echo "📦 尝试配置可用的软件源..."

# 备份原始源
cp /etc/apt/sources.list /etc/apt/sources.list.backup.$(date +%s) 2>/dev/null || true

# 尝试阿里云镜像
echo "📦 尝试阿里云镜像..."
cat > /etc/apt/sources.list << 'EOF'
deb http://mirrors.aliyun.com/ubuntu/ hirsute main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-security main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-updates main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ hirsute-backports main restricted universe multiverse
EOF

apt update 2>/dev/null
if [ $? -eq 0 ]; then
    echo "✅ 阿里云镜像可用"
    try_install_nginx
    exit 0
fi

# 尝试清华镜像
echo "📦 尝试清华镜像..."
cat > /etc/apt/sources.list << 'EOF'
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ hirsute main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ hirsute-updates main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ hirsute-backports main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ hirsute-security main restricted universe multiverse
EOF

apt update 2>/dev/null
if [ $? -eq 0 ]; then
    echo "✅ 清华镜像可用"
    try_install_nginx
    exit 0
fi

# 尝试网易镜像
echo "📦 尝试网易镜像..."
cat > /etc/apt/sources.list << 'EOF'
deb http://mirrors.163.com/ubuntu/ hirsute main restricted universe multiverse
deb http://mirrors.163.com/ubuntu/ hirsute-security main restricted universe multiverse
deb http://mirrors.163.com/ubuntu/ hirsute-updates main restricted universe multiverse
deb http://mirrors.163.com/ubuntu/ hirsute-backports main restricted universe multiverse
EOF

apt update 2>/dev/null
if [ $? -eq 0 ]; then
    echo "✅ 网易镜像可用"
    try_install_nginx
    exit 0
fi

# 如果都不行，尝试官方源
echo "📦 尝试官方源..."
cat > /etc/apt/sources.list << 'EOF'
deb http://archive.ubuntu.com/ubuntu/ hirsute main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu/ hirsute-security main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu/ hirsute-updates main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu/ hirsute-backports main restricted universe multiverse
EOF

apt update 2>/dev/null
if [ $? -eq 0 ]; then
    echo "✅ 官方源可用"
    try_install_nginx
    exit 0
fi

echo "❌ 所有软件源都无法使用，尝试手动安装..."
manual_install_nginx

try_install_nginx() {
    echo "📦 尝试安装Nginx..."
    if apt install -y nginx; then
        echo "✅ Nginx安装成功"
        nginx -v
        return 0
    else
        echo "❌ Nginx安装失败"
        return 1
    fi
}

manual_install_nginx() {
    echo "📦 手动安装Nginx..."
    
    # 尝试下载预编译的nginx
    cd /tmp
    
    # 尝试从多个源下载
    NGINX_URLS=(
        "http://nginx.org/packages/ubuntu/pool/nginx/n/nginx/nginx_1.20.2-1~hirsute_amd64.deb"
        "https://mirrors.aliyun.com/ubuntu/pool/main/n/nginx/nginx_1.18.0-6ubuntu8.2_all.deb"
    )
    
    for url in "${NGINX_URLS[@]}"; do
        echo "尝试从 $url 下载..."
        if wget -q --timeout=30 "$url" -O nginx.deb; then
            echo "✅ 下载成功，尝试安装..."
            if dpkg -i nginx.deb; then
                echo "✅ Nginx手动安装成功"
                return 0
            else
                echo "⚠️  安装包有依赖问题，尝试修复..."
                apt-get install -f -y 2>/dev/null || true
                if dpkg -i nginx.deb; then
                    echo "✅ Nginx安装成功"
                    return 0
                fi
            fi
        fi
        rm -f nginx.deb
    done
    
    echo "❌ 手动安装也失败了"
    echo "💡 建议使用临时方案：./temp-direct-access.sh"
    return 1
}

# 执行安装尝试
if command -v nginx >/dev/null 2>&1; then
    echo "✅ Nginx已安装"
    nginx -v
else
    echo "📦 Nginx未安装，开始安装..."
    try_install_nginx || manual_install_nginx
fi

echo "🔧 网络修复完成"