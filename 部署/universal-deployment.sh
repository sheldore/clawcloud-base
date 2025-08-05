#!/bin/bash

# 通用 Linux 部署脚本 - 党员管理系统
# 支持多种 Linux 发行版

echo "🚀 开始部署党员管理系统..."
echo "================================"

# 检查是否为 root 用户
if [ "$EUID" -ne 0 ]; then
    echo "❌ 请使用 root 用户运行此脚本"
    echo "使用命令: sudo bash universal-deployment.sh"
    exit 1
fi

# 检测系统类型和包管理器
detect_system() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$NAME
        VER=$VERSION_ID
    elif type lsb_release >/dev/null 2>&1; then
        OS=$(lsb_release -si)
        VER=$(lsb_release -sr)
    else
        OS=$(uname -s)
        VER=$(uname -r)
    fi
    
    echo "📋 检测到系统: $OS $VER"
}

# 安装基础包
install_base_packages() {
    echo "📦 安装基础包..."
    
    if command -v apt >/dev/null 2>&1; then
        # Debian/Ubuntu
        apt update -qq
        apt install -y curl wget gnupg2 software-properties-common nano htop unzip
        PACKAGE_MANAGER="apt"
    elif command -v yum >/dev/null 2>&1; then
        # CentOS/RHEL
        yum update -y
        yum install -y curl wget gnupg2 nano htop unzip epel-release
        PACKAGE_MANAGER="yum"
    elif command -v dnf >/dev/null 2>&1; then
        # Fedora/CentOS 8+
        dnf update -y
        dnf install -y curl wget gnupg2 nano htop unzip
        PACKAGE_MANAGER="dnf"
    elif command -v zypper >/dev/null 2>&1; then
        # openSUSE
        zypper refresh
        zypper install -y curl wget gnupg2 nano htop unzip
        PACKAGE_MANAGER="zypper"
    elif command -v apk >/dev/null 2>&1; then
        # Alpine Linux
        apk update
        apk add curl wget gnupg nano htop unzip bash
        PACKAGE_MANAGER="apk"
    else
        echo "❌ 未检测到支持的包管理器"
        exit 1
    fi
    
    echo "✅ 基础包安装完成，使用包管理器: $PACKAGE_MANAGER"
}

# 安装 Node.js
install_nodejs() {
    echo "📦 安装 Node.js..."
    
    # 尝试使用 NodeSource 仓库
    if command -v apt >/dev/null 2>&1; then
        curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
        apt install -y nodejs
    elif command -v yum >/dev/null 2>&1; then
        curl -fsSL https://rpm.nodesource.com/setup_18.x | bash -
        yum install -y nodejs
    elif command -v dnf >/dev/null 2>&1; then
        curl -fsSL https://rpm.nodesource.com/setup_18.x | bash -
        dnf install -y nodejs
    else
        # 通用方法：下载二进制文件
        echo "📦 使用二进制文件安装 Node.js..."
        cd /tmp
        wget https://nodejs.org/dist/v18.19.0/node-v18.19.0-linux-x64.tar.xz
        tar -xf node-v18.19.0-linux-x64.tar.xz
        cp -r node-v18.19.0-linux-x64/* /usr/local/
        rm -rf node-v18.19.0-linux-x64*
    fi
    
    # 验证安装
    if command -v node >/dev/null 2>&1; then
        echo "✅ Node.js 安装成功: $(node --version)"
        echo "✅ npm 版本: $(npm --version)"
    else
        echo "❌ Node.js 安装失败"
        exit 1
    fi
}

# 安装 Nginx
install_nginx() {
    echo "📦 安装 Nginx..."
    
    if command -v apt >/dev/null 2>&1; then
        apt install -y nginx
    elif command -v yum >/dev/null 2>&1; then
        yum install -y nginx
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y nginx
    elif command -v zypper >/dev/null 2>&1; then
        zypper install -y nginx
    elif command -v apk >/dev/null 2>&1; then
        apk add nginx
    else
        echo "❌ 无法安装 Nginx，请手动安装"
        exit 1
    fi
    
    if command -v nginx >/dev/null 2>&1; then
        echo "✅ Nginx 安装成功"
    else
        echo "❌ Nginx 安装失败"
        exit 1
    fi
}

# 创建项目目录和文件
setup_project() {
    echo "📁 创建项目目录..."
    mkdir -p /var/www/party-system
    cd /var/www/party-system
    
    # 创建必要的子目录
    mkdir -p data/{summary,details,logs}
    mkdir -p uploads
    mkdir -p public
    
    # 创建 package.json
    echo "📝 创建 package.json..."
    cat > package.json << 'EOF'
{
  "name": "party-system-universal",
  "version": "1.0.0",
  "description": "党员管理系统-通用版",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "dev": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5",
    "compression": "^1.7.4"
  }
}
EOF
    
    # 安装依赖
    echo "📦 安装项目依赖..."
    npm install --production --no-optional
    
    if [ $? -eq 0 ]; then
        echo "✅ 项目依赖安装成功"
    else
        echo "❌ 项目依赖安装失败"
        exit 1
    fi
}

# 创建应用文件
create_app_files() {
    echo "📝 创建应用文件..."
    
    # 创建服务器文件 (简化版)
    cat > server.js << 'EOF'
const express = require('express');
const multer = require('multer');
const XLSX = require('xlsx');
const fs = require('fs').promises;
const path = require('path');
const cors = require('cors');
const compression = require('compression');

const app = express();
const PORT = process.env.PORT || 3000;

// 中间件
app.use(compression());
app.use(cors());
app.use(express.json({ limit: '50mb' }));
app.use(express.static('public'));

// 文件上传配置
const upload = multer({
    dest: 'uploads/',
    limits: { fileSize: 10 * 1024 * 1024 }
});

// 基础路由
app.get('/api/health', (req, res) => {
    res.json({ status: 'ok', message: '党员管理系统运行正常' });
});

app.get('/api/units', async (req, res) => {
    try {
        const units = [
            { name: '原煤队党支部', fullName: '原煤队党支部' },
            { name: '后勤中心党总支', fullName: '后勤中心党总支' },
            { name: '测试单位A', fullName: '测试单位A' },
            { name: '测试单位B', fullName: '测试单位B' }
        ];
        res.json({ success: true, data: units });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

app.post('/api/data/upload', upload.single('file'), async (req, res) => {
    try {
        const { unit, type } = req.body;
        const file = req.file;
        
        if (!file) {
            return res.status(400).json({ success: false, message: '请选择文件' });
        }
        
        // 读取Excel文件
        const workbook = XLSX.readFile(file.path);
        const sheetName = workbook.SheetNames[0];
        const worksheet = workbook.Sheets[sheetName];
        const data = XLSX.utils.sheet_to_json(worksheet, { header: 1 });
        
        // 保存数据
        const dataDir = path.join('./data/details', unit);
        await fs.mkdir(dataDir, { recursive: true });
        
        const dataFile = path.join(dataDir, `type${type}.json`);
        await fs.writeFile(dataFile, JSON.stringify({
            unit, type, data,
            filename: file.originalname,
            uploadTime: new Date().toISOString(),
            recordCount: data.length - 1
        }, null, 2));
        
        // 清理临时文件
        await fs.unlink(file.path);
        
        res.json({ 
            success: true, 
            message: '数据上传成功',
            recordCount: data.length - 1
        });
        
    } catch (error) {
        if (req.file) {
            try { await fs.unlink(req.file.path); } catch {}
        }
        res.status(500).json({ success: false, message: error.message });
    }
});

app.get('/api/data/summary', async (req, res) => {
    try {
        res.json({ success: true, data: {} });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 党员管理系统服务器启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`📁 数据目录: ${path.resolve('./data')}`);
});
EOF
    
    # 创建简化的前端文件
    cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input[type="file"] { width: 100%; padding: 8px; margin: 5px 0; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; }
        button:hover { background: #0056b3; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        
        <div class="section">
            <h3>选择单位</h3>
            <select id="unitSelect">
                <option value="">请选择单位</option>
            </select>
        </div>
        
        <div class="section">
            <h3>上传数据</h3>
            <div>
                <label>党员数据:</label>
                <input type="file" id="partyMemberFile" accept=".xlsx,.xls" />
                <div id="partyMemberStatus" class="status">等待上传</div>
            </div>
        </div>
        
        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查系统状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>
    </div>

    <script src="https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js"></script>
    <script>
        // 加载单位列表
        fetch('/api/units')
            .then(res => res.json())
            .then(data => {
                if (data.success) {
                    const select = document.getElementById('unitSelect');
                    data.data.forEach(unit => {
                        const option = document.createElement('option');
                        option.value = unit.name;
                        option.textContent = unit.fullName;
                        select.appendChild(option);
                    });
                }
            });
        
        // 文件上传
        document.getElementById('partyMemberFile').addEventListener('change', async (e) => {
            const file = e.target.files[0];
            const unit = document.getElementById('unitSelect').value;
            const status = document.getElementById('partyMemberStatus');
            
            if (!file || !unit) {
                status.textContent = '请选择单位和文件';
                status.className = 'status error';
                return;
            }
            
            const formData = new FormData();
            formData.append('file', file);
            formData.append('unit', unit);
            formData.append('type', '1');
            
            try {
                status.textContent = '上传中...';
                status.className = 'status';
                
                const response = await fetch('/api/data/upload', {
                    method: 'POST',
                    body: formData
                });
                
                const result = await response.json();
                
                if (result.success) {
                    status.textContent = `上传成功 (${result.recordCount} 条记录)`;
                    status.className = 'status success';
                } else {
                    status.textContent = `上传失败: ${result.message}`;
                    status.className = 'status error';
                }
            } catch (error) {
                status.textContent = `上传失败: ${error.message}`;
                status.className = 'status error';
            }
        });
        
        // 检查系统状态
        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = result.message;
                status.className = 'status success';
            } catch (error) {
                status.textContent = '系统连接失败';
                status.className = 'status error';
            }
        }
    </script>
</body>
</html>
EOF
    
    echo "✅ 应用文件创建完成"
}

# 配置 Nginx (通用配置)
configure_nginx() {
    echo "📝 配置 Nginx..."
    
    # 查找 Nginx 配置目录
    if [ -d "/etc/nginx/sites-available" ]; then
        NGINX_SITES_DIR="/etc/nginx/sites-available"
        NGINX_ENABLED_DIR="/etc/nginx/sites-enabled"
    elif [ -d "/etc/nginx/conf.d" ]; then
        NGINX_SITES_DIR="/etc/nginx/conf.d"
        NGINX_ENABLED_DIR="/etc/nginx/conf.d"
    else
        echo "❌ 找不到 Nginx 配置目录"
        return 1
    fi
    
    cat > ${NGINX_SITES_DIR}/party-system.conf << 'EOF'
server {
    listen 80;
    server_name _;
    
    location / {
        root /var/www/party-system/public;
        try_files $uri $uri/ /index.html;
        index index.html;
    }
    
    location /api/ {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_cache_bypass $http_upgrade;
    }
    
    client_max_body_size 50M;
}
EOF
    
    # 启用站点
    if [ -d "/etc/nginx/sites-enabled" ]; then
        ln -sf ${NGINX_SITES_DIR}/party-system.conf ${NGINX_ENABLED_DIR}/
        rm -f ${NGINX_ENABLED_DIR}/default
    fi
    
    # 测试配置
    nginx -t
    echo "✅ Nginx 配置完成"
}

# 创建启动脚本
create_startup_script() {
    echo "📝 创建启动脚本..."
    
    cat > /var/www/party-system/start.sh << 'EOF'
#!/bin/bash
cd /var/www/party-system
echo "🚀 启动党员管理系统..."
node server.js
EOF
    
    chmod +x /var/www/party-system/start.sh
    
    # 尝试创建 systemd 服务
    if command -v systemctl >/dev/null 2>&1; then
        cat > /etc/systemd/system/party-system.service << 'EOF'
[Unit]
Description=Party Management System
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/var/www/party-system
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=10
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF
        
        systemctl daemon-reload
        systemctl enable party-system
        echo "✅ systemd 服务创建完成"
    else
        echo "⚠️  systemd 不可用，请手动启动服务"
    fi
}

# 设置权限
set_permissions() {
    echo "🔐 设置文件权限..."
    chown -R root:root /var/www/party-system
    chmod -R 755 /var/www/party-system
    chmod -R 777 /var/www/party-system/data
    chmod -R 777 /var/www/party-system/uploads
    echo "✅ 权限设置完成"
}

# 启动服务
start_services() {
    echo "🚀 启动服务..."
    
    # 启动 Nginx
    if command -v systemctl >/dev/null 2>&1; then
        systemctl start nginx
        systemctl enable nginx
        systemctl start party-system
    else
        # 手动启动
        nginx
        cd /var/www/party-system
        nohup node server.js > /var/log/party-system.log 2>&1 &
    fi
    
    sleep 3
    
    # 检查服务状态
    if curl -s http://localhost:3000/api/health >/dev/null; then
        echo "✅ 应用服务运行正常"
    else
        echo "❌ 应用服务启动失败"
    fi
    
    if curl -s http://localhost >/dev/null; then
        echo "✅ Nginx 服务运行正常"
    else
        echo "❌ Nginx 服务启动失败"
    fi
}

# 主函数
main() {
    detect_system
    install_base_packages
    install_nodejs
    install_nginx
    setup_project
    create_app_files
    configure_nginx
    create_startup_script
    set_permissions
    start_services
    
    echo ""
    echo "🎉 部署完成！"
    echo "================================"
    echo "📍 访问地址: http://your-server-ip"
    echo "📁 项目目录: /var/www/party-system"
    echo "📊 数据目录: /var/www/party-system/data"
    echo ""
    echo "🔧 管理命令:"
    echo "  手动启动: cd /var/www/party-system && ./start.sh"
    echo "  查看日志: tail -f /var/log/party-system.log"
    echo "  重启 Nginx: systemctl restart nginx (如果支持)"
    echo ""
    echo "✅ 系统已就绪，可以开始使用！"
}

# 运行主函数
main