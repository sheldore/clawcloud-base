#!/bin/bash

# 持久化部署脚本 - 党员管理系统
# 解决容器重启后数据丢失问题

echo "🚀 开始持久化部署党员管理系统..."
echo "================================"

# 创建持久化目录（通常容器会挂载持久化存储到这些目录）
PERSISTENT_DIR="/data/party-system"
BACKUP_DIR="/tmp/party-backup"

# 检查是否存在持久化数据
check_persistent_data() {
    if [ -d "$PERSISTENT_DIR" ] && [ "$(ls -A $PERSISTENT_DIR)" ]; then
        echo "📦 发现持久化数据，正在恢复..."
        return 0
    else
        echo "📦 未发现持久化数据，开始全新安装..."
        return 1
    fi
}

# 备份当前数据
backup_data() {
    echo "💾 备份当前数据..."
    mkdir -p "$BACKUP_DIR"
    
    if [ -d "/var/www/party-system" ]; then
        cp -r /var/www/party-system/data "$BACKUP_DIR/" 2>/dev/null || true
        cp -r /var/www/party-system/uploads "$BACKUP_DIR/" 2>/dev/null || true
        echo "✅ 数据备份完成"
    fi
}

# 恢复数据
restore_data() {
    echo "🔄 恢复持久化数据..."
    
    if [ -d "$PERSISTENT_DIR" ]; then
        # 恢复应用数据
        if [ -d "$PERSISTENT_DIR/data" ]; then
            cp -r "$PERSISTENT_DIR/data" /var/www/party-system/
            echo "✅ 应用数据恢复完成"
        fi
        
        # 恢复上传文件
        if [ -d "$PERSISTENT_DIR/uploads" ]; then
            cp -r "$PERSISTENT_DIR/uploads" /var/www/party-system/
            echo "✅ 上传文件恢复完成"
        fi
        
        # 恢复配置文件
        if [ -f "$PERSISTENT_DIR/units.json" ]; then
            cp "$PERSISTENT_DIR/units.json" /var/www/party-system/data/
            echo "✅ 配置文件恢复完成"
        fi
    fi
}

# 保存数据到持久化目录
save_to_persistent() {
    echo "💾 保存数据到持久化目录..."
    mkdir -p "$PERSISTENT_DIR"
    
    if [ -d "/var/www/party-system/data" ]; then
        cp -r /var/www/party-system/data "$PERSISTENT_DIR/"
    fi
    
    if [ -d "/var/www/party-system/uploads" ]; then
        cp -r /var/www/party-system/uploads "$PERSISTENT_DIR/"
    fi
    
    echo "✅ 数据已保存到持久化目录"
}

# 创建自动恢复脚本
create_recovery_script() {
    echo "📝 创建自动恢复脚本..."
    
    cat > /usr/local/bin/party-recovery.sh << 'RECOVERY_EOF'
#!/bin/bash
# 党员管理系统自动恢复脚本

PERSISTENT_DIR="/data/party-system"
APP_DIR="/var/www/party-system"

echo "🔄 检查并恢复党员管理系统..."

# 检查应用是否存在
if [ ! -d "$APP_DIR" ]; then
    echo "❌ 应用目录不存在，需要重新部署"
    exit 1
fi

# 恢复数据
if [ -d "$PERSISTENT_DIR" ]; then
    echo "📦 恢复持久化数据..."
    
    # 恢复数据目录
    if [ -d "$PERSISTENT_DIR/data" ]; then
        cp -r "$PERSISTENT_DIR/data" "$APP_DIR/"
        chmod -R 777 "$APP_DIR/data"
        echo "✅ 数据目录恢复完成"
    fi
    
    # 恢复上传目录
    if [ -d "$PERSISTENT_DIR/uploads" ]; then
        cp -r "$PERSISTENT_DIR/uploads" "$APP_DIR/"
        chmod -R 777 "$APP_DIR/uploads"
        echo "✅ 上传目录恢复完成"
    fi
fi

# 检查并启动服务
if ! pgrep -f "node server.js" > /dev/null; then
    echo "🚀 启动 Node.js 服务..."
    cd "$APP_DIR"
    nohup node server.js > /var/log/party-system.log 2>&1 &
    echo $! > /var/run/party-system.pid
fi

if ! pgrep nginx > /dev/null; then
    echo "🚀 启动 Nginx 服务..."
    nginx
fi

echo "✅ 系统恢复完成"
RECOVERY_EOF

    chmod +x /usr/local/bin/party-recovery.sh
    echo "✅ 自动恢复脚本创建完成"
}

# 创建定时备份脚本
create_backup_script() {
    echo "📝 创建定时备份脚本..."
    
    cat > /usr/local/bin/party-backup.sh << 'BACKUP_EOF'
#!/bin/bash
# 党员管理系统定时备份脚本

PERSISTENT_DIR="/data/party-system"
APP_DIR="/var/www/party-system"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

echo "💾 开始备份党员管理系统数据..."

# 创建持久化目录
mkdir -p "$PERSISTENT_DIR"

# 备份数据
if [ -d "$APP_DIR/data" ]; then
    cp -r "$APP_DIR/data" "$PERSISTENT_DIR/"
    echo "✅ 数据目录备份完成"
fi

if [ -d "$APP_DIR/uploads" ]; then
    cp -r "$APP_DIR/uploads" "$PERSISTENT_DIR/"
    echo "✅ 上传目录备份完成"
fi

# 创建时间戳备份
BACKUP_WITH_TIME="$PERSISTENT_DIR/backup_$TIMESTAMP"
mkdir -p "$BACKUP_WITH_TIME"

if [ -d "$APP_DIR/data" ]; then
    cp -r "$APP_DIR/data" "$BACKUP_WITH_TIME/"
fi

if [ -d "$APP_DIR/uploads" ]; then
    cp -r "$APP_DIR/uploads" "$BACKUP_WITH_TIME/"
fi

# 清理旧备份（保留最近5个）
cd "$PERSISTENT_DIR"
ls -dt backup_* 2>/dev/null | tail -n +6 | xargs rm -rf 2>/dev/null || true

echo "✅ 备份完成: $BACKUP_WITH_TIME"
BACKUP_EOF

    chmod +x /usr/local/bin/party-backup.sh
    echo "✅ 定时备份脚本创建完成"
}

# 创建快速部署脚本
create_quick_deploy() {
    echo "📝 创建快速部署脚本..."
    
    cat > /usr/local/bin/party-quick-deploy.sh << 'QUICK_EOF'
#!/bin/bash
# 党员管理系统快速部署脚本

echo "⚡ 快速部署党员管理系统..."

# 检查基础环境
if ! command -v node >/dev/null 2>&1; then
    echo "📦 安装 Node.js..."
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt install -y nodejs
fi

if ! command -v nginx >/dev/null 2>&1; then
    echo "📦 安装 Nginx..."
    apt update -qq
    apt install -y nginx
fi

# 创建项目目录
mkdir -p /var/www/party-system/{data/{summary,details,logs},uploads,public}
cd /var/www/party-system

# 创建 package.json（如果不存在）
if [ ! -f "package.json" ]; then
    cat > package.json << 'PKG_EOF'
{
  "name": "party-system-persistent",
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
PKG_EOF
    npm install --production --no-optional
fi

# 恢复数据
/usr/local/bin/party-recovery.sh

echo "✅ 快速部署完成"
echo "📍 访问地址: http://111.67.195.31"
QUICK_EOF

    chmod +x /usr/local/bin/party-quick-deploy.sh
    echo "✅ 快速部署脚本创建完成"
}

# 主部署流程
main_deploy() {
    # 检查是否需要恢复
    if check_persistent_data; then
        echo "🔄 执行恢复流程..."
        # 先进行快速环境检查
        if ! command -v node >/dev/null 2>&1 || ! command -v nginx >/dev/null 2>&1; then
            echo "📦 安装缺失的基础环境..."
            apt update -qq
            
            if ! command -v node >/dev/null 2>&1; then
                curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
                apt install -y nodejs
            fi
            
            if ! command -v nginx >/dev/null 2>&1; then
                apt install -y nginx
            fi
        fi
        
        # 快速创建基础结构
        mkdir -p /var/www/party-system/{data/{summary,details,logs},uploads,public}
        cd /var/www/party-system
        
        # 恢复数据
        restore_data
        
        echo "✅ 恢复流程完成，跳过完整安装"
        return 0
    fi
    
    # 全新安装流程
    echo "🆕 执行全新安装流程..."
    
    # 备份现有数据（如果有）
    backup_data
    
    # 1. 更新系统并安装基础包
    echo "📦 更新系统包..."
    apt update -qq
    apt upgrade -y -qq
    apt install -y curl wget gnupg2 software-properties-common nano htop unzip

    # 2. 安装 Node.js
    echo "📦 安装 Node.js..."
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt install -y nodejs

    # 3. 安装 Nginx
    echo "📦 安装 Nginx..."
    apt install -y nginx

    # 4. 创建项目目录
    echo "📁 创建项目目录..."
    mkdir -p /var/www/party-system
    cd /var/www/party-system
    mkdir -p data/{summary,details,logs}
    mkdir -p uploads
    mkdir -p public

    # 5. 创建 package.json
    echo "📝 创建 package.json..."
    cat > package.json << 'PACKAGE_EOF'
{
  "name": "party-system-persistent",
  "version": "1.0.0",
  "description": "党员管理系统-持久化版",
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
PACKAGE_EOF

    # 6. 安装依赖
    echo "📦 安装项目依赖..."
    npm install --production --no-optional

    # 7. 创建应用文件（简化版，重点是稳定性）
    echo "📝 创建应用文件..."
    cat > server.js << 'SERVER_EOF'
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
        
        // 清理临时文件
        try { await fs.unlink(file.path); } catch {}
        
        // 自动备份
        setTimeout(() => {
            require('child_process').exec('/usr/local/bin/party-backup.sh', (error) => {
                if (error) console.error('备份失败:', error);
            });
        }, 1000);
        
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

// 定期备份
setInterval(() => {
    require('child_process').exec('/usr/local/bin/party-backup.sh', (error) => {
        if (error) console.error('定期备份失败:', error);
        else console.log('定期备份完成');
    });
}, 5 * 60 * 1000); // 每5分钟备份一次

app.listen(PORT, () => {
    console.log(`🚀 党员管理系统服务器启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`📁 数据目录: ${path.resolve(CONFIG.dataDir)}`);
    console.log(`🔐 管理员密码: ${CONFIG.adminPassword}`);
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
SERVER_EOF

    # 创建简化的前端文件
    echo "📝 创建前端文件..."
    cat > public/index.html << 'HTML_EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统</title>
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
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>🏛️ 党员管理系统</h1>
            <p>持久化版本 - 数据自动保存</p>
        </header>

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

        // 单位选择
        document.getElementById('unitSelect').addEventListener('change', (e) => {
            currentUnit = e.target.value;
            updateStatistics();
        });

        // 文件上传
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

        // 检查系统状态
        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            try {
                status.textContent = '检查中...';
                status.className = 'status';
                
                const response = await fetch('/api/health');
                const result = await response.json();
                
                status.textContent = `✅ ${result.message} (运行时间: ${Math.floor(result.uptime)}秒)`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 系统连接失败: ${error.message}`;
                status.className = 'status error';
            }
        }

        // 更新统计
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

        // 导出数据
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
HTML_EOF

    # 配置 Nginx
    echo "📝 配置 Nginx..."
    cat > /etc/nginx/sites-available/party-system << 'NGINX_EOF'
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
NGINX_EOF

    ln -sf /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
    rm -f /etc/nginx/sites-enabled/default
    nginx -t

    # 设置权限
    echo "🔐 设置文件权限..."
    chown -R root:root /var/www/party-system
    chmod -R 755 /var/www/party-system
    chmod -R 777 /var/www/party-system/data
    chmod -R 777 /var/www/party-system/uploads

    # 保存到持久化目录
    save_to_persistent
}

# 执行主部署流程
main_deploy

# 创建管理脚本
create_recovery_script
create_backup_script
create_quick_deploy

# 启动服务
echo "🚀 启动服务..."
nginx
cd /var/www/party-system
nohup node server.js > /var/log/party-system.log 2>&1 &
echo $! > /var/run/party-system.pid

sleep 3

# 检查服务状态
echo "📊 检查服务状态..."
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ Node.js 应用运行正常"
else
    echo "❌ Node.js 应用启动失败"
    tail -10 /var/log/party-system.log
fi

if curl -s http://localhost >/dev/null; then
    echo "✅ Nginx 服务运行正常"
else
    echo "❌ Nginx 服务启动失败"
fi

echo ""
echo "🎉 持久化部署完成！"
echo "================================"
echo "📍 访问地址: http://111.67.195.31"
echo "🔐 管理员密码: admin123"
echo "📁 项目目录: /var/www/party-system"
echo "📊 数据目录: /var/www/party-system/data"
echo "💾 持久化目录: /data/party-system"
echo ""
echo "🔧 管理命令:"
echo "  快速重新部署: /usr/local/bin/party-quick-deploy.sh"
echo "  手动备份: /usr/local/bin/party-backup.sh"
echo "  恢复数据: /usr/local/bin/party-recovery.sh"
echo "  查看日志: tail -f /var/log/party-system.log"
echo ""
echo "📝 重要特性:"
echo "  ✅ 数据自动备份（每5分钟）"
echo "  ✅ 服务器重启后数据保持"
echo "  ✅ 快速恢复机制"
echo "  ✅ 多重备份保护"
echo ""
echo "⚡ 下次服务器重启后，只需运行:"
echo "   /usr/local/bin/party-quick-deploy.sh"
echo ""
echo "✅ 系统已就绪，数据将自动保存！"