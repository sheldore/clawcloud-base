#!/bin/bash

# 爪云服务器最小资源部署脚本
# 适用于 Ubuntu 20.04/22.04 镜像
# 最小配置：0.1核CPU + 256M内存 + 5GB存储

echo "🚀 开始部署党员管理系统（最小资源版本）..."

# 1. 系统优化和基础环境
echo "📦 更新系统包..."
apt update -qq
apt upgrade -y -qq

# 安装必要的基础包（最小化安装）
apt install -y curl wget gnupg2 software-properties-common

# 2. 安装 Node.js（使用官方仓库，版本更稳定）
echo "📦 安装 Node.js..."
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt install -y nodejs

# 验证安装
node_version=$(node --version)
npm_version=$(npm --version)
echo "✅ Node.js 版本: $node_version"
echo "✅ npm 版本: $npm_version"

# 3. 安装 Nginx（轻量级配置）
echo "📦 安装 Nginx..."
apt install -y nginx

# 4. 创建项目目录
echo "📁 创建项目目录..."
mkdir -p /var/www/party-system
cd /var/www/party-system

# 创建必要的子目录
mkdir -p data/{summary,details,logs}
mkdir -p uploads
mkdir -p public

# 5. 创建 package.json（最小依赖版本）
echo "📝 创建 package.json..."
cat > package.json << 'EOF'
{
  "name": "party-system-minimal",
  "version": "1.0.0",
  "description": "党员管理系统-最小资源版",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5"
  }
}
EOF

# 6. 安装 Node.js 依赖
echo "📦 安装项目依赖..."
npm install --production --no-optional

# 7. 创建优化的服务器文件
echo "📝 创建服务器文件..."
cat > server.js << 'EOF'
// 最小资源版本的服务器
const express = require('express');
const multer = require('multer');
const XLSX = require('xlsx');
const fs = require('fs').promises;
const path = require('path');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3000;

// 配置（针对小内存优化）
const CONFIG = {
    adminPassword: 'admin123',
    dataDir: './data',
    maxFileSize: 5 * 1024 * 1024, // 限制为5MB
    allowedExtensions: ['.xlsx', '.xls']
};

// 中间件（最小化配置）
app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.static('public'));

// 文件上传配置（内存优化）
const upload = multer({
    dest: 'uploads/',
    limits: { fileSize: CONFIG.maxFileSize }
});

// 简化的文件锁（内存友好版本）
const locks = new Set();

async function withLock(key, fn) {
    while (locks.has(key)) {
        await new Promise(resolve => setTimeout(resolve, 10));
    }
    locks.add(key);
    try {
        return await fn();
    } finally {
        locks.delete(key);
    }
}

// 基础API路由
app.post('/api/auth/admin', (req, res) => {
    const { password } = req.body;
    if (password === CONFIG.adminPassword) {
        res.json({ success: true, token: 'admin-token' });
    } else {
        res.status(401).json({ success: false, message: '密码错误' });
    }
});

app.get('/api/units', async (req, res) => {
    try {
        const unitsFile = path.join(CONFIG.dataDir, 'units.json');
        let units = [];
        try {
            const data = await fs.readFile(unitsFile, 'utf8');
            units = JSON.parse(data);
        } catch (e) {
            // 如果文件不存在，返回默认单位
            units = [
                { name: '测试单位A', fullName: '测试单位A' },
                { name: '测试单位B', fullName: '测试单位B' }
            ];
        }
        res.json({ success: true, data: units });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 其他API路由...（简化版本）
app.post('/api/data/upload', upload.single('file'), async (req, res) => {
    try {
        const { unit, type } = req.body;
        const file = req.file;
        
        if (!file) {
            return res.status(400).json({ success: false, message: '请选择文件' });
        }
        
        // 简化的数据处理
        const workbook = XLSX.readFile(file.path);
        const sheetName = workbook.SheetNames[0];
        const worksheet = workbook.Sheets[sheetName];
        const data = XLSX.utils.sheet_to_json(worksheet, { header: 1 });
        
        // 保存数据（简化版本）
        const dataFile = path.join(CONFIG.dataDir, `${unit}_${type}.json`);
        await withLock(dataFile, async () => {
            await fs.writeFile(dataFile, JSON.stringify({
                unit, type, data, 
                uploadTime: new Date().toISOString(),
                recordCount: data.length - 1
            }));
        });
        
        // 清理临时文件
        await fs.unlink(file.path);
        
        res.json({ success: true, recordCount: data.length - 1 });
        
    } catch (error) {
        if (req.file) {
            try { await fs.unlink(req.file.path); } catch {}
        }
        res.status(500).json({ success: false, message: error.message });
    }
});

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 服务器启动成功: http://localhost:${PORT}`);
    console.log(`💾 数据目录: ${path.resolve(CONFIG.dataDir)}`);
    console.log(`🔐 管理员密码: ${CONFIG.adminPassword}`);
});
EOF

# 8. 配置 Nginx（最小化配置）
echo "⚙️ 配置 Nginx..."
cat > /etc/nginx/sites-available/party-system << 'EOF'
server {
    listen 80;
    server_name _;
    
    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
    
    client_max_body_size 10M;
}
EOF

# 启用站点
ln -sf /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# 测试 Nginx 配置
nginx -t

# 9. 创建系统服务（替代PM2，节省内存）
echo "⚙️ 创建系统服务..."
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

# 10. 设置权限
echo "🔐 设置文件权限..."
chown -R www-data:www-data /var/www/party-system
chmod -R 755 /var/www/party-system

# 11. 启动服务
echo "🚀 启动服务..."
systemctl daemon-reload
systemctl enable party-system
systemctl start party-system
systemctl reload nginx

# 12. 系统优化（针对小内存）
echo "⚡ 系统优化..."

# 创建小的交换文件（如果内存很小）
if [ $(free -m | awk 'NR==2{print $2}') -lt 1024 ]; then
    echo "💾 创建交换文件..."
    fallocate -l 512M /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# 优化系统参数
echo "vm.swappiness=10" >> /etc/sysctl.conf
echo "vm.vfs_cache_pressure=50" >> /etc/sysctl.conf
sysctl -p

# 13. 清理不必要的包
echo "🧹 清理系统..."
apt autoremove -y
apt autoclean

# 14. 显示部署结果
echo ""
echo "🎉 部署完成！"
echo "================================"
echo "📍 访问地址: http://$(curl -s ifconfig.me)"
echo "🔐 管理员密码: admin123"
echo "📁 项目目录: /var/www/party-system"
echo "📊 服务状态: systemctl status party-system"
echo "📝 查看日志: journalctl -u party-system -f"
echo "🌐 Nginx状态: systemctl status nginx"
echo ""
echo "💡 提示："
echo "1. 请修改管理员密码（编辑 server.js 文件）"
echo "2. 如需域名，请配置DNS解析"
echo "3. 建议定期备份 data/ 目录"
echo ""
echo "🔧 常用命令："
echo "- 重启服务: systemctl restart party-system"
echo "- 查看日志: journalctl -u party-system -f"
echo "- 备份数据: tar -czf backup.tar.gz data/"
EOF

chmod +x minimal-deployment.sh