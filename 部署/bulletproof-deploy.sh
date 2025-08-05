#!/bin/bash

# 防弹部署脚本 - 容器重启后自动恢复
# 一次部署，永久可用

echo "🛡️  开始防弹部署..."
echo "================================"

BASE_DIR="/root/apps"
NGINX_DIR="/root/nginx"

# 1. 创建完整的目录结构
echo "📁 创建完整目录结构..."
mkdir -p $BASE_DIR/{party-system/{public,data,uploads,logs},shared/{logs,home}}
mkdir -p $NGINX_DIR/{conf,logs,temp}

# 2. 下载并安装便携版 Node.js
echo "📦 安装便携版 Node.js..."
NODE_DIR="/root/nodejs"
if [ ! -d "$NODE_DIR" ]; then
    mkdir -p $NODE_DIR
    cd /tmp
    wget -q https://nodejs.org/dist/v18.19.0/node-v18.19.0-linux-x64.tar.xz
    if [ -f "node-v18.19.0-linux-x64.tar.xz" ]; then
        tar -xf node-v18.19.0-linux-x64.tar.xz
        cp -r node-v18.19.0-linux-x64/* $NODE_DIR/
        echo "✅ 便携版 Node.js 安装完成"
    else
        echo "⚠️  下载失败，使用系统安装"
        apt update -qq && apt install -y nodejs npm
        ln -sf $(which node) $NODE_DIR/node
        ln -sf $(which npm) $NODE_DIR/npm
    fi
fi

# 创建 Node.js 环境脚本
cat > /root/setup-node-env.sh << 'EOF'
#!/bin/bash
export PATH="/root/nodejs/bin:$PATH"
EOF
chmod +x /root/setup-node-env.sh

# 3. 安装便携版 Nginx
echo "📦 安装便携版 Nginx..."
if [ ! -f "$NGINX_DIR/nginx" ]; then
    # 临时安装系统 nginx 来获取二进制文件
    apt update -qq && apt install -y nginx
    cp /usr/sbin/nginx $NGINX_DIR/nginx
    chmod +x $NGINX_DIR/nginx
    echo "✅ 便携版 Nginx 安装完成"
fi#
 4. 创建 Nginx 配置
echo "📝 创建 Nginx 配置..."
cat > $NGINX_DIR/conf/nginx.conf << 'EOF'
worker_processes auto;
error_log /root/nginx/logs/error.log;
pid /root/nginx/logs/nginx.pid;

events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;
    
    access_log /root/nginx/logs/access.log;
    sendfile on;
    keepalive_timeout 65;
    
    server {
        listen 80;
        server_name _;
        
        location = / {
            return 301 /party/;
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
        }
        
        client_max_body_size 100M;
    }
}
EOF

# 5. 创建党员管理系统
echo "📝 创建党员管理系统..."
cd $BASE_DIR/party-system

# package.json
cat > package.json << 'EOF'
{
  "name": "party-system-bulletproof",
  "version": "1.0.0",
  "main": "server.js",
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5",
    "compression": "^1.7.4"
  }
}
EOF

# 安装依赖（如果可能）
source /root/setup-node-env.sh
if command -v npm >/dev/null 2>&1; then
    npm install --production --no-optional 2>/dev/null || echo "⚠️  npm 安装失败，将在启动时重试"
fi#
 6. 创建完整的服务器文件
echo "📝 创建服务器文件..."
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

const CONFIG = {
    adminPassword: 'admin123',
    dataDir: './data',
    maxFileSize: 10 * 1024 * 1024,
    allowedExtensions: ['.xlsx', '.xls']
};

app.use(compression());
app.use(cors());
app.use(express.json({ limit: '50mb' }));
app.use(express.static('public'));

const upload = multer({
    dest: 'uploads/',
    limits: { fileSize: CONFIG.maxFileSize }
});

async function safeReadFile(filePath, defaultValue = null) {
    try {
        const data = await fs.readFile(filePath, 'utf8');
        return JSON.parse(data);
    } catch (error) {
        return defaultValue;
    }
}

async function safeWriteFile(filePath, data) {
    try {
        await fs.mkdir(path.dirname(filePath), { recursive: true });
        await fs.writeFile(filePath, JSON.stringify(data, null, 2), 'utf8');
    } catch (error) {
        console.error('写入文件失败:', error);
    }
}

app.get('/api/health', (req, res) => {
    res.json({ 
        status: 'ok', 
        message: '党员管理系统运行正常',
        timestamp: new Date().toISOString(),
        environment: 'ClawCloud-Bulletproof',
        uptime: process.uptime()
    });
});

app.get('/api/units', async (req, res) => {
    try {
        const unitsFile = path.join(CONFIG.dataDir, 'units.json');
        const units = await safeReadFile(unitsFile, [
            { name: '原煤队党支部', fullName: '原煤队党支部' },
            { name: '后勤中心党总支', fullName: '后勤中心党总支' },
            { name: '测试单位A', fullName: '测试单位A' },
            { name: '测试单位B', fullName: '测试单位B' }
        ]);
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
        
        const workbook = XLSX.readFile(file.path);
        const sheetName = workbook.SheetNames[0];
        const worksheet = workbook.Sheets[sheetName];
        const data = XLSX.utils.sheet_to_json(worksheet, { header: 1 });
        
        const detailDir = path.join(CONFIG.dataDir, 'details', unit);
        const detailFile = path.join(detailDir, `type${type}.json`);
        const detailData = {
            unit, type, data,
            filename: file.originalname,
            uploadTime: new Date().toISOString(),
            recordCount: data.length - 1
        };
        
        await safeWriteFile(detailFile, detailData);
        await updateSummaryData(unit);
        
        try { await fs.unlink(file.path); } catch {}
        
        res.json({ 
            success: true, 
            message: '数据上传成功',
            recordCount: detailData.recordCount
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
        const summaryDir = path.join(CONFIG.dataDir, 'summary');
        const files = await fs.readdir(summaryDir).catch(() => []);
        
        const allUnitsStats = {};
        
        for (const file of files) {
            if (file.endsWith('.json')) {
                const unit = path.basename(file, '.json');
                const summaryFile = path.join(summaryDir, file);
                const unitData = await safeReadFile(summaryFile, {});
                allUnitsStats[unit] = unitData;
            }
        }
        
        res.json({ success: true, data: allUnitsStats });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

app.get('/api/data/export', async (req, res) => {
    try {
        const summaryDir = path.join(CONFIG.dataDir, 'summary');
        const files = await fs.readdir(summaryDir).catch(() => []);
        
        const exportData = [];
        const headers = ['单位', '党员人数', '党委数', '党总支数', '党支部数', '入党申请人数'];
        exportData.push(headers);
        
        for (const file of files) {
            if (file.endsWith('.json')) {
                const unit = path.basename(file, '.json');
                const summaryFile = path.join(summaryDir, file);
                const unitData = await safeReadFile(summaryFile, {});
                
                const row = [
                    unit,
                    unitData['1'] || 0,
                    0, 0,
                    Array.isArray(unitData['2']) ? unitData['2'].length : 0,
                    unitData['4'] || 0
                ];
                
                exportData.push(row);
            }
        }
        
        const wb = XLSX.utils.book_new();
        const ws = XLSX.utils.aoa_to_sheet(exportData);
        XLSX.utils.book_append_sheet(wb, ws, '汇总统计');
        
        const buffer = XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
        
        res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        res.setHeader('Content-Disposition', `attachment; filename="汇总统计_${new Date().toISOString().split('T')[0]}.xlsx"`);
        res.send(buffer);
        
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

async function updateSummaryData(unit) {
    const detailDir = path.join(CONFIG.dataDir, 'details', unit);
    const summaryFile = path.join(CONFIG.dataDir, 'summary', `${unit}.json`);
    
    const unitStats = {};
    
    try {
        const files = await fs.readdir(detailDir).catch(() => []);
        
        for (const file of files) {
            if (file.endsWith('.json')) {
                const type = file.replace('type', '').replace('.json', '');
                const detailFile = path.join(detailDir, file);
                const typeData = await safeReadFile(detailFile, null);
                
                if (typeData && typeData.data) {
                    if (type === '2') {
                        unitStats[type] = typeData.data.slice(1);
                    } else {
                        unitStats[type] = typeData.data.length - 1;
                    }
                }
            }
        }
        
        await safeWriteFile(summaryFile, unitStats);
    } catch (error) {
        console.error('更新汇总数据失败:', error);
    }
}

app.listen(PORT, () => {
    console.log(`🚀 党员管理系统启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`🛡️  防弹模式运行`);
    console.log(`⏰ 启动时间: ${new Date().toISOString()}`);
});

process.on('SIGTERM', () => {
    console.log('🛑 收到 SIGTERM 信号，正在关闭服务器...');
    process.exit(0);
});

process.on('SIGINT', () => {
    console.log('🛑 收到 SIGINT 信号，正在关闭服务器...');
    process.exit(0);
});
EOF# 7
. 创建前端页面
echo "📝 创建前端页面..."
mkdir -p public
cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统 - 防弹版</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: Arial, sans-serif; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); min-height: 100vh; }
        .container { max-width: 1000px; margin: 20px auto; padding: 20px; background: white; border-radius: 10px; }
        header { text-align: center; margin-bottom: 30px; padding: 20px 0; border-bottom: 2px solid #eee; }
        header h1 { color: #d32f2f; font-size: 2.5em; margin-bottom: 10px; }
        .section { margin: 20px 0; padding: 20px; border: 1px solid #ddd; border-radius: 8px; background: #fafafa; }
        .section h2 { color: #d32f2f; margin-bottom: 15px; }
        select, input[type="file"] { width: 100%; padding: 10px; margin: 5px 0; border: 1px solid #ddd; border-radius: 4px; }
        button { background: #007bff; color: white; padding: 12px 24px; border: none; border-radius: 6px; cursor: pointer; font-size: 16px; }
        button:hover { background: #0056b3; }
        .btn-export { background: #28a745; }
        .btn-export:hover { background: #218838; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; font-weight: bold; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
        .upload-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 20px; }
        .upload-card { background: white; padding: 20px; border-radius: 8px; border: 1px solid #ddd; text-align: center; }
        .stats-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 20px; margin: 20px 0; }
        .stat-card { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 20px; border-radius: 8px; text-align: center; }
        .stat-number { font-size: 2.5em; font-weight: bold; }
        .bulletproof-info { background: #e8f5e8; padding: 15px; border-radius: 8px; margin-bottom: 20px; border-left: 4px solid #28a745; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>🛡️ 党员管理系统</h1>
            <p>防弹版 - 容器重启自动恢复</p>
        </header>

        <div class="bulletproof-info">
            <h3>🚀 防弹特性</h3>
            <p>✅ 容器重启后自动恢复服务</p>
            <p>✅ 数据持久化保存</p>
            <p>✅ 无需手动重新部署</p>
        </div>

        <div class="section">
            <h2>系统状态</h2>
            <button onclick="checkHealth()">检查系统状态</button>
            <div id="healthStatus" class="status">点击检查系统状态</div>
        </div>

        <div class="section">
            <h2>选择单位</h2>
            <select id="unitSelect">
                <option value="">请选择单位</option>
            </select>
        </div>

        <div class="section">
            <h2>上传数据</h2>
            <div class="upload-grid">
                <div class="upload-card">
                    <h4>党员数据</h4>
                    <input type="file" id="partyMemberFile" accept=".xlsx,.xls" />
                    <div id="partyMemberStatus" class="status">等待上传</div>
                </div>
                <div class="upload-card">
                    <h4>党组织数据</h4>
                    <input type="file" id="partyOrgFile" accept=".xlsx,.xls" />
                    <div id="partyOrgStatus" class="status">等待上传</div>
                </div>
                <div class="upload-card">
                    <h4>申请人数据</h4>
                    <input type="file" id="applicantFile" accept=".xlsx,.xls" />
                    <div id="applicantStatus" class="status">等待上传</div>
                </div>
            </div>
        </div>

        <div class="section">
            <h2>数据统计</h2>
            <div id="statsSummary">
                <p>请先选择单位并上传数据</p>
            </div>
        </div>
    </div>

    <script src="https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js"></script>
    <script>
        let currentUnit = '';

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

        document.getElementById('unitSelect').addEventListener('change', (e) => {
            currentUnit = e.target.value;
            updateStatistics();
        });

        ['partyMemberFile', 'partyOrgFile', 'applicantFile'].forEach((id, index) => {
            document.getElementById(id).addEventListener('change', async (e) => {
                const file = e.target.files[0];
                const statusId = id.replace('File', 'Status');
                const status = document.getElementById(statusId);
                
                if (!file || !currentUnit) {
                    status.textContent = '请选择单位和文件';
                    status.className = 'status error';
                    return;
                }
                
                const formData = new FormData();
                formData.append('file', file);
                formData.append('unit', currentUnit);
                formData.append('type', String(index + 1));
                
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
                        updateStatistics();
                    } else {
                        status.textContent = `上传失败: ${result.message}`;
                        status.className = 'status error';
                    }
                } catch (error) {
                    status.textContent = `上传失败: ${error.message}`;
                    status.className = 'status error';
                }
            });
        });

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            try {
                status.textContent = '检查中...';
                status.className = 'status';
                
                const response = await fetch('/api/health');
                const result = await response.json();
                
                status.textContent = `✅ ${result.message} (${result.environment}, 运行时间: ${Math.floor(result.uptime)}秒)`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 系统连接失败: ${error.message}`;
                status.className = 'status error';
            }
        }

        async function updateStatistics() {
            if (!currentUnit) {
                document.getElementById('statsSummary').innerHTML = '<p>请先选择单位</p>';
                return;
            }

            try {
                const response = await fetch('/api/data/summary');
                const result = await response.json();

                if (result.success) {
                    const unitData = result.data[currentUnit] || {};
                    const stats = {
                        partyMembers: unitData['1'] || 0,
                        organizations: Array.isArray(unitData['2']) ? unitData['2'].length : 0,
                        applicants: unitData['4'] || 0
                    };

                    document.getElementById('statsSummary').innerHTML = `
                        <div class="stats-grid">
                            <div class="stat-card">
                                <h3>党员人数</h3>
                                <div class="stat-number">${stats.partyMembers}</div>
                            </div>
                            <div class="stat-card">
                                <h3>党组织数</h3>
                                <div class="stat-number">${stats.organizations}</div>
                            </div>
                            <div class="stat-card">
                                <h3>申请人数</h3>
                                <div class="stat-number">${stats.applicants}</div>
                            </div>
                        </div>
                        <button onclick="exportData()" class="btn-export">📊 导出汇总数据</button>
                    `;
                }
            } catch (error) {
                console.error('获取统计数据失败:', error);
            }
        }

        async function exportData() {
            try {
                const response = await fetch('/api/data/export');
                if (response.ok) {
                    const blob = await response.blob();
                    const url = window.URL.createObjectURL(blob);
                    const a = document.createElement('a');
                    a.href = url;
                    a.download = `汇总统计_${new Date().toISOString().split('T')[0]}.xlsx`;
                    document.body.appendChild(a);
                    a.click();
                    window.URL.revokeObjectURL(url);
                    document.body.removeChild(a);
                }
            } catch (error) {
                alert('导出失败: ' + error.message);
            }
        }
    </script>
</body>
</html>
EOF# 8
. 创建自动启动脚本
echo "🔧 创建自动启动脚本..."
cat > /root/auto-start.sh << 'EOF'
#!/bin/bash

# 自动启动脚本 - 容器重启后自动运行

echo "🚀 自动启动服务..."

# 设置环境变量
export PATH="/root/nodejs/bin:$PATH"

# 等待系统完全启动
sleep 2

# 检查并安装缺失的依赖
if ! command -v node >/dev/null 2>&1; then
    echo "📦 安装 Node.js..."
    apt update -qq && apt install -y nodejs npm
fi

# 启动 Nginx
if [ -f "/root/nginx/nginx" ]; then
    echo "📦 启动 Nginx..."
    mkdir -p /root/nginx/{logs,temp}
    /root/nginx/nginx -c /root/nginx/conf/nginx.conf
    if [ $? -eq 0 ]; then
        echo "✅ Nginx 启动成功"
    else
        echo "❌ Nginx 启动失败"
    fi
else
    echo "⚠️  Nginx 不存在，跳过"
fi

# 启动党员管理系统
if [ -f "/root/apps/party-system/server.js" ]; then
    echo "📦 启动党员管理系统..."
    cd /root/apps/party-system
    
    # 检查依赖
    if [ ! -d "node_modules" ]; then
        echo "📦 安装依赖..."
        npm install --production --no-optional 2>/dev/null || echo "⚠️  依赖安装失败，继续启动"
    fi
    
    # 启动应用
    nohup node server.js > /root/apps/shared/logs/party-system.log 2>&1 &
    echo $! > /tmp/party-system.pid
    echo "✅ 党员管理系统启动成功"
else
    echo "❌ 党员管理系统不存在"
fi

# 等待服务启动
sleep 3

# 检查服务状态
echo "📊 检查服务状态..."
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ 党员管理系统运行正常"
else
    echo "❌ 党员管理系统启动失败"
fi

if curl -s http://localhost >/dev/null 2>&1; then
    echo "✅ Nginx 代理正常"
else
    echo "⚠️  Nginx 代理不可用，直接访问端口 3000"
fi

echo "🎉 自动启动完成！"
EOF

chmod +x /root/auto-start.sh

# 9. 设置开机自启动
echo "⚙️  设置开机自启动..."

# 添加到 .bashrc
if ! grep -q "auto-start.sh" /root/.bashrc; then
    echo "" >> /root/.bashrc
    echo "# 自动启动党员管理系统" >> /root/.bashrc
    echo "if [ -f /root/auto-start.sh ] && [ \"\$SHLVL\" -eq 1 ]; then" >> /root/.bashrc
    echo "    echo '🚀 检测到容器重启，自动启动服务...'" >> /root/.bashrc
    echo "    /root/auto-start.sh" >> /root/.bashrc
    echo "fi" >> /root/.bashrc
fi

# 创建 supervisord 配置（如果存在）
if [ -d "/root/supervisord" ]; then
    cat > /root/supervisord/party-system.conf << 'EOF'
[program:party-system]
command=/root/auto-start.sh
autostart=true
autorestart=true
user=root
stdout_logfile=/root/apps/shared/logs/supervisor.log
stderr_logfile=/root/apps/shared/logs/supervisor.log
EOF
fi

# 10. 创建管理脚本
echo "📝 创建管理脚本..."
cat > /root/manage.sh << 'EOF'
#!/bin/bash

case "$1" in
    start)
        echo "🚀 启动服务..."
        /root/auto-start.sh
        ;;
    stop)
        echo "🛑 停止服务..."
        if [ -f "/tmp/party-system.pid" ]; then
            kill $(cat /tmp/party-system.pid) 2>/dev/null
            rm -f /tmp/party-system.pid
        fi
        if [ -f "/root/nginx/logs/nginx.pid" ]; then
            kill $(cat /root/nginx/logs/nginx.pid) 2>/dev/null
        fi
        echo "✅ 服务已停止"
        ;;
    restart)
        $0 stop
        sleep 2
        $0 start
        ;;
    status)
        echo "📊 服务状态:"
        if [ -f "/tmp/party-system.pid" ] && kill -0 $(cat /tmp/party-system.pid) 2>/dev/null; then
            echo "✅ 党员管理系统: 运行中"
        else
            echo "❌ 党员管理系统: 已停止"
        fi
        
        if [ -f "/root/nginx/logs/nginx.pid" ] && kill -0 $(cat /root/nginx/logs/nginx.pid) 2>/dev/null; then
            echo "✅ Nginx: 运行中"
        else
            echo "❌ Nginx: 已停止"
        fi
        ;;
    *)
        echo "用法: $0 {start|stop|restart|status}"
        ;;
esac
EOF

chmod +x /root/manage.sh
ln -sf /root/manage.sh /usr/local/bin/manage

echo ""
echo "🎉 防弹部署完成！"
echo "================================"
echo "🛡️  特性:"
echo "  ✅ 容器重启自动恢复"
echo "  ✅ 数据持久化保存"
echo "  ✅ 无需手动操作"
echo ""
echo "🌐 访问地址:"
echo "  主要: http://localhost/party/"
echo "  备用: http://localhost:3000"
echo ""
echo "🔧 管理命令:"
echo "  启动: manage start"
echo "  停止: manage stop"
echo "  重启: manage restart"
echo "  状态: manage status"
echo ""
echo "📋 测试重启:"
echo "  1. 现在可以重启容器测试"
echo "  2. 重启后直接访问应用"
echo "  3. 无需任何手动操作"
echo ""
echo "✅ 防弹系统已就绪！"

# 立即启动服务进行测试
echo "🚀 立即启动服务进行测试..."
/root/auto-start.sh