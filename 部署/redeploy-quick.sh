#!/bin/bash

# 快速重新部署脚本
# 适用于主机地址变化后的快速恢复

NEW_HOST="https://tttasnfiqggw.ap-southeast-1.clawcloudrun.com"
echo "🔄 开始快速重新部署..."
echo "🌐 新主机地址: $NEW_HOST"
echo "================================"

# 1. 检查系统环境
echo "🔍 检查系统环境..."
if command -v node >/dev/null 2>&1; then
    echo "✅ Node.js 已安装: $(node --version)"
else
    echo "❌ Node.js 未安装，开始安装..."
    # 尝试多种安装方式
    if curl -fsSL https://deb.nodesource.com/setup_18.x | bash - && apt install -y nodejs; then
        echo "✅ Node.js 安装成功"
    elif snap install node --classic; then
        echo "✅ Node.js 通过snap安装成功"
        ln -sf /snap/bin/node /usr/bin/node
        ln -sf /snap/bin/npm /usr/bin/npm
    else
        echo "❌ Node.js 安装失败，尝试手动安装..."
        cd /tmp
        wget https://nodejs.org/dist/v18.19.0/node-v18.19.0-linux-x64.tar.xz
        tar -xf node-v18.19.0-linux-x64.tar.xz
        cp -r node-v18.19.0-linux-x64/* /usr/local/
        echo "✅ Node.js 手动安装完成"
    fi
fi

# 2. 检查并恢复数据
echo "📦 检查持久化数据..."
if [ -d "/data/party-system" ]; then
    echo "✅ 发现持久化数据，开始恢复..."
    
    # 创建应用目录
    mkdir -p /var/www/party-system/{data,uploads,public}
    
    # 恢复数据
    cp -r /data/party-system/data /var/www/party-system/ 2>/dev/null || true
    cp -r /data/party-system/uploads /var/www/party-system/ 2>/dev/null || true
    
    echo "✅ 数据恢复完成"
else
    echo "⚠️  未发现持久化数据，将进行全新部署"
fi

# 3. 创建或恢复应用文件
echo "📝 创建应用文件..."
cd /var/www/party-system

# 创建package.json
cat > package.json << 'EOF'
{
  "name": "party-system-redeploy",
  "version": "1.0.0",
  "description": "党员管理系统-重新部署版",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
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

# 4. 安装依赖
echo "📦 安装项目依赖..."
if npm install --production --no-optional; then
    echo "✅ 依赖安装成功"
else
    echo "⚠️  npm安装失败，尝试使用缓存或跳过"
fi

# 5. 创建服务器文件（简化版，确保能快速启动）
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
const PORT = process.env.PORT || 80;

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
        host: 'https://tttasnfiqggw.ap-southeast-1.clawcloudrun.com'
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
        
        // 自动备份到持久化目录
        setTimeout(() => {
            backupToPersistent();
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

async function backupToPersistent() {
    try {
        const persistentDir = '/data/party-system';
        await fs.mkdir(persistentDir, { recursive: true });
        
        // 备份数据
        if (await fs.access('./data').then(() => true).catch(() => false)) {
            await fs.cp('./data', `${persistentDir}/data`, { recursive: true }).catch(() => {});
        }
        
        if (await fs.access('./uploads').then(() => true).catch(() => false)) {
            await fs.cp('./uploads', `${persistentDir}/uploads`, { recursive: true }).catch(() => {});
        }
        
        console.log('✅ 数据已备份到持久化目录');
    } catch (error) {
        console.error('备份失败:', error);
    }
}

// 定期备份
setInterval(backupToPersistent, 5 * 60 * 1000);

app.listen(PORT, () => {
    console.log(`🚀 党员管理系统启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`🌐 公网地址: https://tttasnfiqggw.ap-southeast-1.clawcloudrun.com`);
    console.log(`📁 数据目录: ${path.resolve(CONFIG.dataDir)}`);
    console.log(`⏰ 启动时间: ${new Date().toISOString()}`);
});

process.on('SIGTERM', () => {
    console.log('🛑 收到 SIGTERM 信号，正在关闭服务器...');
    backupToPersistent().finally(() => process.exit(0));
});

process.on('SIGINT', () => {
    console.log('🛑 收到 SIGINT 信号，正在关闭服务器...');
    backupToPersistent().finally(() => process.exit(0));
});
EOF

# 6. 创建前端文件（简化版）
echo "📝 创建前端文件..."
mkdir -p public
cat > public/index.html << 'EOF'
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
            <p>重新部署版本 - 数据自动保存</p>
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
                
                status.textContent = `✅ ${result.message} (${result.timestamp})`;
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
EOF

# 7. 设置权限
echo "🔐 设置文件权限..."
chown -R root:root /var/www/party-system
chmod -R 755 /var/www/party-system
chmod -R 777 /var/www/party-system/data 2>/dev/null || true
chmod -R 777 /var/www/party-system/uploads 2>/dev/null || true

# 8. 启动服务
echo "🚀 启动服务..."
cd /var/www/party-system

# 停止可能存在的旧进程
pkill -f "node server.js" 2>/dev/null || true

# 启动新服务
nohup node server.js > /var/log/party-system.log 2>&1 &
echo $! > /var/run/party-system.pid

sleep 3

# 9. 检查服务状态
echo "📊 检查服务状态..."
if curl -s http://localhost/api/health >/dev/null; then
    echo "✅ 服务启动成功"
else
    echo "❌ 服务启动失败，查看日志:"
    tail -10 /var/log/party-system.log
fi

echo ""
echo "🎉 快速重新部署完成！"
echo "================================"
echo "🌐 访问地址: $NEW_HOST"
echo "📁 项目目录: /var/www/party-system"
echo "📊 查看日志: tail -f /var/log/party-system.log"
echo "🛑 停止服务: kill \$(cat /var/run/party-system.pid)"
echo ""
echo "✅ 系统已就绪，数据会自动备份！"