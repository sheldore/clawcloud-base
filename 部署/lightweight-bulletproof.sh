#!/bin/bash

# 轻量级防弹部署 - 避免内存问题和超时

echo "🛡️  轻量级防弹部署..."
echo "================================"

BASE_DIR="/root/apps"

# 1. 快速创建基础结构
echo "📁 创建基础结构..."
mkdir -p $BASE_DIR/party-system/{public,data,uploads}
mkdir -p $BASE_DIR/logs

# 2. 创建最小化的 package.json
echo "📝 创建 package.json..."
cd $BASE_DIR/party-system
cat > package.json << 'EOF'
{
  "name": "party-system-light",
  "version": "1.0.0",
  "main": "server.js",
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5"
  }
}
EOF

# 3. 创建轻量级服务器
echo "📝 创建轻量级服务器..."
cat > server.js << 'EOF'
const express = require('express');
const multer = require('multer');
const XLSX = require('xlsx');
const fs = require('fs');
const path = require('path');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.static('public'));

const upload = multer({ dest: 'uploads/' });

// 简化的文件操作
function readJsonFile(filePath, defaultValue = null) {
    try {
        if (fs.existsSync(filePath)) {
            return JSON.parse(fs.readFileSync(filePath, 'utf8'));
        }
        return defaultValue;
    } catch (error) {
        return defaultValue;
    }
}

function writeJsonFile(filePath, data) {
    try {
        const dir = path.dirname(filePath);
        if (!fs.existsSync(dir)) {
            fs.mkdirSync(dir, { recursive: true });
        }
        fs.writeFileSync(filePath, JSON.stringify(data, null, 2));
        return true;
    } catch (error) {
        console.error('写入失败:', error);
        return false;
    }
}

// API 路由
app.get('/api/health', (req, res) => {
    res.json({ 
        status: 'ok', 
        message: '党员管理系统运行正常',
        timestamp: new Date().toISOString(),
        version: 'lightweight'
    });
});

app.get('/api/units', (req, res) => {
    const units = [
        { name: '原煤队党支部', fullName: '原煤队党支部' },
        { name: '后勤中心党总支', fullName: '后勤中心党总支' },
        { name: '测试单位A', fullName: '测试单位A' },
        { name: '测试单位B', fullName: '测试单位B' }
    ];
    res.json({ success: true, data: units });
});

app.post('/api/data/upload', upload.single('file'), (req, res) => {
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
        
        const detailFile = path.join('./data', `${unit}_${type}.json`);
        const detailData = {
            unit, type, data,
            filename: file.originalname,
            uploadTime: new Date().toISOString(),
            recordCount: data.length - 1
        };
        
        writeJsonFile(detailFile, detailData);
        
        // 清理临时文件
        try { fs.unlinkSync(file.path); } catch {}
        
        res.json({ 
            success: true, 
            message: '数据上传成功',
            recordCount: detailData.recordCount
        });
        
    } catch (error) {
        if (req.file) {
            try { fs.unlinkSync(req.file.path); } catch {}
        }
        res.status(500).json({ success: false, message: error.message });
    }
});

app.get('/api/data/summary', (req, res) => {
    try {
        const dataDir = './data';
        const files = fs.existsSync(dataDir) ? fs.readdirSync(dataDir) : [];
        
        const summary = {};
        
        files.forEach(file => {
            if (file.endsWith('.json')) {
                const data = readJsonFile(path.join(dataDir, file));
                if (data) {
                    if (!summary[data.unit]) {
                        summary[data.unit] = {};
                    }
                    summary[data.unit][data.type] = data.recordCount;
                }
            }
        });
        
        res.json({ success: true, data: summary });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

app.get('/api/data/export', (req, res) => {
    try {
        const dataDir = './data';
        const files = fs.existsSync(dataDir) ? fs.readdirSync(dataDir) : [];
        
        const exportData = [];
        const headers = ['单位', '党员人数', '党组织数', '申请人数'];
        exportData.push(headers);
        
        const summary = {};
        files.forEach(file => {
            if (file.endsWith('.json')) {
                const data = readJsonFile(path.join(dataDir, file));
                if (data) {
                    if (!summary[data.unit]) {
                        summary[data.unit] = { '1': 0, '2': 0, '4': 0 };
                    }
                    summary[data.unit][data.type] = data.recordCount;
                }
            }
        });
        
        Object.keys(summary).forEach(unit => {
            const row = [
                unit,
                summary[unit]['1'] || 0,
                summary[unit]['2'] || 0,
                summary[unit]['4'] || 0
            ];
            exportData.push(row);
        });
        
        const wb = XLSX.utils.book_new();
        const ws = XLSX.utils.aoa_to_sheet(exportData);
        XLSX.utils.book_append_sheet(wb, ws, '汇总统计');
        
        const buffer = XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
        
        res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        res.setHeader('Content-Disposition', 'attachment; filename="汇总统计.xlsx"');
        res.send(buffer);
        
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

app.listen(PORT, () => {
    console.log(`🚀 轻量级党员管理系统启动`);
    console.log(`📍 地址: http://localhost:${PORT}`);
});
EOF

echo "✅ 轻量级服务器创建完成"# 
4. 创建简化前端
echo "📝 创建简化前端..."
mkdir -p public
cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统 - 轻量版</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
        .stats { display: flex; gap: 20px; }
        .stat-card { flex: 1; background: #007bff; color: white; padding: 20px; border-radius: 8px; text-align: center; }
        .stat-number { font-size: 2em; font-weight: bold; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <p style="text-align: center;">轻量版 - 快速稳定</p>

        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>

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
            <div>
                <label>党组织数据:</label>
                <input type="file" id="partyOrgFile" accept=".xlsx,.xls" />
                <div id="partyOrgStatus" class="status">等待上传</div>
            </div>
            <div>
                <label>申请人数据:</label>
                <input type="file" id="applicantFile" accept=".xlsx,.xls" />
                <div id="applicantStatus" class="status">等待上传</div>
            </div>
        </div>

        <div class="section">
            <h3>数据统计</h3>
            <div id="statsSummary">请先选择单位并上传数据</div>
        </div>
    </div>

    <script src="https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js"></script>
    <script>
        let currentUnit = '';

        // 加载单位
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

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message} (${result.version})`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 连接失败: ${error.message}`;
                status.className = 'status error';
            }
        }

        async function updateStatistics() {
            if (!currentUnit) {
                document.getElementById('statsSummary').innerHTML = '请先选择单位';
                return;
            }

            try {
                const response = await fetch('/api/data/summary');
                const result = await response.json();

                if (result.success) {
                    const unitData = result.data[currentUnit] || {};
                    
                    document.getElementById('statsSummary').innerHTML = `
                        <div class="stats">
                            <div class="stat-card">
                                <h4>党员人数</h4>
                                <div class="stat-number">${unitData['1'] || 0}</div>
                            </div>
                            <div class="stat-card">
                                <h4>党组织数</h4>
                                <div class="stat-number">${unitData['2'] || 0}</div>
                            </div>
                            <div class="stat-card">
                                <h4>申请人数</h4>
                                <div class="stat-number">${unitData['4'] || 0}</div>
                            </div>
                        </div>
                        <button onclick="exportData()" style="background: #28a745; margin-top: 15px;">📊 导出数据</button>
                    `;
                }
            } catch (error) {
                console.error('统计失败:', error);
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
                    a.download = '汇总统计.xlsx';
                    a.click();
                    window.URL.revokeObjectURL(url);
                }
            } catch (error) {
                alert('导出失败');
            }
        }
    </script>
</body>
</html>
EOF

# 5. 创建超简单的自启动脚本
echo "🔧 创建自启动脚本..."
cat > /root/quick-start.sh << 'EOF'
#!/bin/bash

echo "⚡ 快速启动..."

# 检查 Node.js
if ! command -v node >/dev/null 2>&1; then
    apt update -qq && apt install -y nodejs npm
fi

# 启动应用
cd /root/apps/party-system

# 快速安装依赖（如果需要）
if [ ! -d "node_modules" ]; then
    npm install --production --no-optional --silent
fi

# 启动服务
nohup node server.js > /root/apps/logs/app.log 2>&1 &
echo $! > /tmp/party.pid

echo "✅ 启动完成"
echo "📍 访问: http://localhost:3000"
EOF

chmod +x /root/quick-start.sh

# 6. 添加到 .bashrc（简化版）
if ! grep -q "quick-start.sh" /root/.bashrc; then
    echo "" >> /root/.bashrc
    echo "# 自动启动" >> /root/.bashrc
    echo "if [ -f /root/quick-start.sh ] && [ ! -f /tmp/party.pid ]; then" >> /root/.bashrc
    echo "    /root/quick-start.sh" >> /root/.bashrc
    echo "fi" >> /root/.bashrc
fi

# 7. 创建管理脚本
cat > /root/manage-light.sh << 'EOF'
#!/bin/bash

case "$1" in
    start)
        /root/quick-start.sh
        ;;
    stop)
        if [ -f "/tmp/party.pid" ]; then
            kill $(cat /tmp/party.pid) 2>/dev/null
            rm -f /tmp/party.pid
        fi
        echo "✅ 已停止"
        ;;
    status)
        if [ -f "/tmp/party.pid" ] && kill -0 $(cat /tmp/party.pid) 2>/dev/null; then
            echo "✅ 运行中"
        else
            echo "❌ 已停止"
        fi
        ;;
    *)
        echo "用法: $0 {start|stop|status}"
        ;;
esac
EOF

chmod +x /root/manage-light.sh

echo ""
echo "🎉 轻量级防弹部署完成！"
echo "================================"
echo "💡 特点:"
echo "  ⚡ 超轻量级，避免内存问题"
echo "  🛡️  容器重启自动恢复"
echo "  📦 最小依赖，快速启动"
echo ""
echo "🌐 访问地址: http://localhost:3000"
echo ""
echo "🔧 管理命令:"
echo "  启动: /root/manage-light.sh start"
echo "  停止: /root/manage-light.sh stop"
echo "  状态: /root/manage-light.sh status"
echo ""
echo "🚀 立即启动测试..."
/root/quick-start.sh

sleep 3
echo ""
echo "📊 检查状态..."
if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ 系统运行正常！"
    echo "📍 现在可以访问: http://localhost:3000"
else
    echo "⚠️  启动中，请稍等..."
fi

echo ""
echo "🧪 测试重启恢复:"
echo "  1. 重启容器"
echo "  2. 重新登录"
echo "  3. 系统自动启动"
echo "  4. 直接访问应用"