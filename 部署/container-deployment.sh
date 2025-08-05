#!/bin/bash

# 容器环境部署脚本 - 党员管理系统
# 适用于 Ubuntu 容器环境（无 systemd）

echo "🚀 开始部署党员管理系统（容器版）..."
echo "================================"

# 1. 更新系统并安装基础包
echo "📦 更新系统包..."
apt update -qq
apt upgrade -y -qq

# 安装必要的基础包
apt install -y curl wget gnupg2 software-properties-common nano htop unzip

# 2. 安装 Node.js
echo "📦 安装 Node.js..."
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt install -y nodejs

# 验证安装
node_version=$(node --version)
npm_version=$(npm --version)
echo "✅ Node.js 版本: $node_version"
echo "✅ npm 版本: $npm_version"

# 3. 安装 Nginx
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

# 5. 创建 package.json
echo "📝 创建 package.json..."
cat > package.json << 'EOF'
{
  "name": "party-system-container",
  "version": "1.0.0",
  "description": "党员管理系统-容器版",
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

# 6. 安装 Node.js 依赖
echo "📦 安装项目依赖..."
npm install --production --no-optional

# 7. 创建完整的服务器文件
echo "📝 创建服务器文件..."
cat > server.js << 'EOF'
// 党员管理系统 - 容器版服务器端代码
const express = require('express');
const multer = require('multer');
const XLSX = require('xlsx');
const fs = require('fs').promises;
const path = require('path');
const crypto = require('crypto');
const cors = require('cors');
const compression = require('compression');

const app = express();
const PORT = process.env.PORT || 3000;

// 配置
const CONFIG = {
    adminPassword: 'admin123',
    dataDir: './data',
    maxFileSize: 10 * 1024 * 1024,
    allowedExtensions: ['.xlsx', '.xls']
};

// 中间件
app.use(compression());
app.use(cors());
app.use(express.json({ limit: '50mb' }));
app.use(express.static('public'));

// 文件上传配置
const upload = multer({
    dest: 'uploads/',
    limits: { fileSize: CONFIG.maxFileSize },
    fileFilter: (req, file, cb) => {
        const ext = path.extname(file.originalname).toLowerCase();
        if (CONFIG.allowedExtensions.includes(ext)) {
            cb(null, true);
        } else {
            cb(new Error('只支持 Excel 文件格式'));
        }
    }
});

// 安全读写文件
async function safeReadFile(filePath, defaultValue = null) {
    try {
        const data = await fs.readFile(filePath, 'utf8');
        return JSON.parse(data);
    } catch (error) {
        if (error.code === 'ENOENT') {
            return defaultValue;
        }
        throw error;
    }
}

async function safeWriteFile(filePath, data) {
    await fs.writeFile(filePath, JSON.stringify(data, null, 2), 'utf8');
}

// API 路由

// 健康检查
app.get('/api/health', (req, res) => {
    res.json({ 
        status: 'ok', 
        message: '党员管理系统运行正常',
        timestamp: new Date().toISOString()
    });
});

// 管理员验证
app.post('/api/auth/admin', (req, res) => {
    const { password } = req.body;
    
    if (password === CONFIG.adminPassword) {
        const token = crypto.randomBytes(32).toString('hex');
        res.json({ 
            success: true, 
            token,
            message: '管理员验证成功' 
        });
    } else {
        res.status(401).json({ 
            success: false, 
            message: '密码错误' 
        });
    }
});

// 获取单位列表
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

// 上传明细数据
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
        
        // 保存明细数据
        const detailDir = path.join(CONFIG.dataDir, 'details', unit);
        await fs.mkdir(detailDir, { recursive: true });
        
        const detailFile = path.join(detailDir, `type${type}.json`);
        const detailData = {
            unit,
            type,
            data,
            filename: file.originalname,
            uploadTime: new Date().toISOString(),
            recordCount: data.length - 1
        };
        
        await safeWriteFile(detailFile, detailData);
        
        // 更新汇总数据
        await updateSummaryData(unit);
        
        // 清理临时文件
        await fs.unlink(file.path);
        
        res.json({ 
            success: true, 
            message: '数据上传成功',
            recordCount: detailData.recordCount
        });
        
    } catch (error) {
        if (req.file) {
            try {
                await fs.unlink(req.file.path);
            } catch {}
        }
        res.status(500).json({ success: false, message: error.message });
    }
});

// 获取汇总统计数据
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

// 导出汇总数据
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
                    0, // 党委数
                    0, // 党总支数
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

// 辅助函数
async function updateSummaryData(unit) {
    const detailDir = path.join(CONFIG.dataDir, 'details', unit);
    const summaryFile = path.join(CONFIG.dataDir, 'summary', `${unit}.json`);
    
    const unitStats = {};
    
    try {
        const files = await fs.readdir(detailDir);
        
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
        
        await fs.mkdir(path.dirname(summaryFile), { recursive: true });
        await safeWriteFile(summaryFile, unitStats);
    } catch (error) {
        console.error('更新汇总数据失败:', error);
    }
}

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 党员管理系统服务器启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`📁 数据目录: ${path.resolve(CONFIG.dataDir)}`);
    console.log(`🔐 管理员密码: ${CONFIG.adminPassword}`);
    console.log(`⏰ 启动时间: ${new Date().toISOString()}`);
});

// 优雅关闭
process.on('SIGTERM', () => {
    console.log('🛑 收到 SIGTERM 信号，正在关闭服务器...');
    process.exit(0);
});

process.on('SIGINT', () => {
    console.log('🛑 收到 SIGINT 信号，正在关闭服务器...');
    process.exit(0);
});
EOF

# 8. 创建前端 HTML 文件
echo "📝 创建前端 HTML 文件..."
cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统</title>
    <link rel="stylesheet" href="styles.css">
</head>
<body>
    <div class="container">
        <header>
            <h1>🏛️ 党员管理系统</h1>
            <p>容器版本 - 多用户协作</p>
        </header>

        <main>
            <!-- 系统状态 -->
            <section class="step-section">
                <h2>系统状态</h2>
                <div class="status-section">
                    <button onclick="checkHealth()" class="btn btn-primary">检查系统状态</button>
                    <div id="healthStatus" class="status-display">点击检查系统状态</div>
                </div>
            </section>

            <!-- 第一步：单位选择 -->
            <section class="step-section">
                <h2>第一步：选择单位</h2>
                <div class="unit-selection">
                    <select id="unitSelect">
                        <option value="">请选择单位</option>
                    </select>
                    <div class="unit-info" id="unitInfo"></div>
                </div>
            </section>

            <!-- 第二步：明细数据上传 -->
            <section class="step-section">
                <h2>第二步：上传明细数据</h2>
                <div class="detail-upload-section">
                    <div class="upload-grid">
                        <div class="upload-card">
                            <h4>党员数据</h4>
                            <input type="file" id="partyMemberFile" accept=".xlsx,.xls" />
                            <div class="upload-status" id="partyMemberStatus">等待上传</div>
                        </div>
                        <div class="upload-card">
                            <h4>党组织数据</h4>
                            <input type="file" id="partyOrgFile" accept=".xlsx,.xls" />
                            <div class="upload-status" id="partyOrgStatus">等待上传</div>
                        </div>
                        <div class="upload-card">
                            <h4>申请人数据</h4>
                            <input type="file" id="applicantFile" accept=".xlsx,.xls" />
                            <div class="upload-status" id="applicantStatus">等待上传</div>
                        </div>
                    </div>
                </div>
            </section>

            <!-- 第三步：数据统计与导出 -->
            <section class="step-section statistics">
                <h2>第三步：数据统计与导出</h2>
                <div class="stats-container">
                    <div class="stats-summary" id="statsSummary">
                        <p>请先选择单位并上传数据</p>
                    </div>
                </div>
            </section>
        </main>

        <!-- 进度条 -->
        <div class="progress-overlay" id="progressOverlay" style="display: none;">
            <div class="progress-modal">
                <div class="progress-content">
                    <h3 id="progressTitle">处理中...</h3>
                    <div class="progress-bar">
                        <div class="progress-fill" id="progressFill"></div>
                    </div>
                    <p id="progressText">0%</p>
                </div>
            </div>
        </div>
    </div>

    <script src="https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js"></script>
    <script src="script.js"></script>
</body>
</html>
EOF

# 9. 创建前端 JavaScript 文件
echo "📝 创建前端 JavaScript 文件..."
cat > public/script.js << 'EOF'
// 党员管理系统 - 容器版前端代码
class PartyDataManager {
    constructor() {
        this.currentUnit = '';
        this.apiBaseUrl = '/api';
        this.init();
    }

    async init() {
        this.bindEvents();
        await this.loadUnitsFromServer();
        this.restoreSessionState();
        this.updateStatistics();
    }

    bindEvents() {
        // 单位选择
        const unitSelect = document.getElementById('unitSelect');
        if (unitSelect) {
            unitSelect.addEventListener('change', (e) => {
                this.currentUnit = e.target.value;
                this.saveSessionState();
                this.updateStatistics();
            });
        }

        // 文件上传事件
        this.setupFileUpload('partyMemberFile', 'partyMemberStatus', '1');
        this.setupFileUpload('partyOrgFile', 'partyOrgStatus', '2');
        this.setupFileUpload('applicantFile', 'applicantStatus', '4');
    }

    async loadUnitsFromServer() {
        try {
            const response = await fetch(`${this.apiBaseUrl}/units`);
            const result = await response.json();
            
            if (result.success) {
                this.populateUnitSelect(result.data);
            }
        } catch (error) {
            console.error('加载单位列表失败:', error);
        }
    }

    populateUnitSelect(units) {
        const unitSelect = document.getElementById('unitSelect');
        if (!unitSelect) return;

        unitSelect.innerHTML = '<option value="">请选择单位</option>';
        
        units.forEach(unit => {
            const option = document.createElement('option');
            option.value = unit.name;
            option.textContent = unit.fullName || unit.name;
            unitSelect.appendChild(option);
        });
    }

    setupFileUpload(fileInputId, statusId, dataType) {
        const fileInput = document.getElementById(fileInputId);
        const statusDiv = document.getElementById(statusId);
        
        if (!fileInput || !statusDiv) return;

        fileInput.addEventListener('change', async (e) => {
            const file = e.target.files[0];
            if (!file) return;

            await this.uploadDetailData(file, dataType, statusDiv);
        });
    }

    async uploadDetailData(file, dataType, statusDiv) {
        if (!this.currentUnit) {
            this.showMessage('请先选择单位', 'error');
            return;
        }

        try {
            statusDiv.textContent = '上传中...';
            statusDiv.className = 'upload-status uploading';

            const formData = new FormData();
            formData.append('file', file);
            formData.append('unit', this.currentUnit);
            formData.append('type', dataType);

            const response = await fetch(`${this.apiBaseUrl}/data/upload`, {
                method: 'POST',
                body: formData
            });

            const result = await response.json();

            if (result.success) {
                statusDiv.textContent = `上传成功 (${result.recordCount} 条记录)`;
                statusDiv.className = 'upload-status success';
                await this.updateStatistics();
            } else {
                throw new Error(result.message);
            }
        } catch (error) {
            statusDiv.textContent = `上传失败: ${error.message}`;
            statusDiv.className = 'upload-status error';
        }
    }

    async updateStatistics() {
        if (!this.currentUnit) {
            const summaryDiv = document.getElementById('statsSummary');
            if (summaryDiv) {
                summaryDiv.innerHTML = '<p>请先选择单位</p>';
            }
            return;
        }

        try {
            const response = await fetch(`${this.apiBaseUrl}/data/summary`);
            const result = await response.json();

            if (result.success) {
                this.displayStatistics(result.data);
            }
        } catch (error) {
            console.error('获取统计数据失败:', error);
        }
    }

    displayStatistics(allUnitsData) {
        const summaryDiv = document.getElementById('statsSummary');
        if (!summaryDiv) return;

        const unitData = allUnitsData[this.currentUnit] || {};
        
        const stats = {
            partyMembers: unitData['1'] || 0,
            organizations: Array.isArray(unitData['2']) ? unitData['2'].length : 0,
            applicants: unitData['4'] || 0
        };

        summaryDiv.innerHTML = `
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
            <div class="export-section">
                <button onclick="partyDataManager.exportData()" class="btn btn-export">
                    📊 导出汇总数据
                </button>
            </div>
        `;
    }

    async exportData() {
        try {
            const response = await fetch(`${this.apiBaseUrl}/data/export`);
            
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
                
                this.showMessage('导出成功', 'success');
            } else {
                throw new Error('导出失败');
            }
        } catch (error) {
            this.showMessage(`导出失败: ${error.message}`, 'error');
        }
    }

    showMessage(message, type = 'info') {
        const messageDiv = document.createElement('div');
        messageDiv.className = `message message-${type}`;
        messageDiv.textContent = message;
        messageDiv.style.cssText = `
            position: fixed;
            top: 20px;
            right: 20px;
            padding: 10px 20px;
            border-radius: 4px;
            color: white;
            z-index: 10000;
            background: ${type === 'success' ? '#4CAF50' : type === 'error' ? '#f44336' : '#2196F3'};
        `;
        
        document.body.appendChild(messageDiv);
        
        setTimeout(() => {
            if (messageDiv.parentNode) {
                messageDiv.parentNode.removeChild(messageDiv);
            }
        }, 3000);
    }

    saveSessionState() {
        localStorage.setItem('partySystem_currentUnit', this.currentUnit);
    }

    restoreSessionState() {
        const savedUnit = localStorage.getItem('partySystem_currentUnit');
        if (savedUnit) {
            this.currentUnit = savedUnit;
            const unitSelect = document.getElementById('unitSelect');
            if (unitSelect) {
                unitSelect.value = savedUnit;
            }
        }
    }
}

// 全局函数
async function checkHealth() {
    const statusDiv = document.getElementById('healthStatus');
    try {
        statusDiv.textContent = '检查中...';
        statusDiv.className = 'status-display checking';
        
        const response = await fetch('/api/health');
        const result = await response.json();
        
        statusDiv.textContent = `✅ ${result.message} (${result.timestamp})`;
        statusDiv.className = 'status-display success';
    } catch (error) {
        statusDiv.textContent = `❌ 系统连接失败: ${error.message}`;
        statusDiv.className = 'status-display error';
    }
}

// 初始化系统
let partyDataManager;
document.addEventListener('DOMContentLoaded', () => {
    partyDataManager = new PartyDataManager();
});
EOF

# 10. 创建 CSS 样式文件
echo "📝 创建 CSS 样式文件..."
cat > public/styles.css << 'EOF'
/* 党员管理系统样式 - 容器版 */
* {
    margin: 0;
    padding: 0;
    box-sizing: border-box;
}

body {
    font-family: 'Microsoft YaHei', Arial, sans-serif;
    line-height: 1.6;
    color: #333;
    background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
    min-height: 100vh;
}

.container {
    max-width: 1200px;
    margin: 0 auto;
    padding: 20px;
    background: white;
    margin-top: 20px;
    margin-bottom: 20px;
    border-radius: 10px;
    box-shadow: 0 10px 30px rgba(0,0,0,0.1);
}

header {
    text-align: center;
    margin-bottom: 30px;
    padding: 20px 0;
    border-bottom: 2px solid #eee;
}

header h1 {
    color: #d32f2f;
    font-size: 2.5em;
    margin-bottom: 10px;
}

header p {
    color: #666;
    font-size: 1.1em;
}

.step-section {
    margin-bottom: 30px;
    padding: 20px;
    border: 1px solid #ddd;
    border-radius: 8px;
    background: #fafafa;
}

.step-section h2 {
    color: #d32f2f;
    margin-bottom: 15px;
    font-size: 1.4em;
}

.status-section {
    text-align: center;
}

.status-display {
    margin-top: 15px;
    padding: 10px;
    border-radius: 4px;
    font-weight: bold;
}

.status-display.success {
    background: #d4edda;
    color: #155724;
    border: 1px solid #c3e6cb;
}

.status-display.error {
    background: #f8d7da;
    color: #721c24;
    border: 1px solid #f5c6cb;
}

.status-display.checking {
    background: #d1ecf1;
    color: #0c5460;
    border: 1px solid #bee5eb;
}

.unit-selection select {
    width: 100%;
    padding: 10px;
    font-size: 16px;
    border: 1px solid #ddd;
    border-radius: 4px;
    background: white;
}

.detail-upload-section .upload-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
    gap: 20px;
}

.upload-card {
    background: white;
    padding: 20px;
    border-radius: 8px;
    border: 1px solid #ddd;
    text-align: center;
}

.upload-card h4 {
    margin-bottom: 15px;
    color: #333;
}

.upload-card input[type="file"] {
    width: 100%;
    margin-bottom: 10px;
}

.upload-status {
    padding: 5px 10px;
    border-radius: 4px;
    font-size: 14px;
    font-weight: bold;
}

.upload-status.success {
    background: #d4edda;
    color: #155724;
    border: 1px solid #c3e6cb;
}

.upload-status.error {
    background: #f8d7da;
    color: #721c24;
    border: 1px solid #f5c6cb;
}

.upload-status.uploading {
    background: #d1ecf1;
    color: #0c5460;
    border: 1px solid #bee5eb;
}

.btn {
    padding: 12px 24px;
    border: none;
    border-radius: 6px;
    cursor: pointer;
    font-size: 16px;
    font-weight: bold;
    transition: all 0.3s ease;
}

.btn-primary {
    background: #007bff;
    color: white;
}

.btn-primary:hover:not(:disabled) {
    background: #0056b3;
}

.btn-export {
    background: #28a745;
    color: white;
}

.btn-export:hover {
    background: #218838;
}

.statistics {
    background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%);
}

.stats-container {
    background: white;
    padding: 20px;
    border-radius: 8px;
}

.stats-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
    gap: 20px;
    margin-bottom: 20px;
}

.stat-card {
    background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
    color: white;
    padding: 20px;
    border-radius: 8px;
    text-align: center;
}

.stat-card h3 {
    margin-bottom: 10px;
    font-size: 1.1em;
}

.stat-number {
    font-size: 2.5em;
    font-weight: bold;
}

.export-section {
    text-align: center;
    padding-top: 20px;
    border-top: 1px solid #eee;
}

.progress-overlay {
    position: fixed;
    top: 0;
    left: 0;
    width: 100%;
    height: 100%;
    background: rgba(0,0,0,0.5);
    display: flex;
    justify-content: center;
    align-items: center;
    z-index: 9999;
}

.progress-modal {
    background: white;
    padding: 30px;
    border-radius: 10px;
    text-align: center;
    min-width: 300px;
}

.progress-content h3 {
    margin-bottom: 20px;
    color: #333;
}

.progress-bar {
    width: 100%;
    height: 20px;
    background: #f0f0f0;
    border-radius: 10px;
    overflow: hidden;
    margin-bottom: 10px;
}

.progress-fill {
    height: 100%;
    background: linear-gradient(90deg, #667eea, #764ba2);
    transition: width 0.3s ease;
    width: 0%;
}

@media (max-width: 768px) {
    .container {
        margin: 10px;
        padding: 15px;
    }
    
    .upload-grid {
        grid-template-columns: 1fr;
    }
    
    .stats-grid {
        grid-template-columns: 1fr;
    }
    
    header h1 {
        font-size: 2em;
    }
}
EOF

# 11. 配置 Nginx（容器版）
echo "📝 配置 Nginx..."
cat > /etc/nginx/sites-available/party-system << 'EOF'
server {
    listen 80;
    server_name _;
    
    # 静态文件
    location / {
        root /var/www/party-system/public;
        try_files $uri $uri/ /index.html;
        index index.html;
    }
    
    # API 代理
    location /api/ {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }
    
    # 文件上传大小限制
    client_max_body_size 50M;
    
    # 安全头
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header X-Content-Type-Options "nosniff" always;
}
EOF

# 启用站点
ln -sf /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# 测试 Nginx 配置
nginx -t

# 12. 创建启动脚本（容器版）
echo "📝 创建启动脚本..."
cat > /var/www/party-system/start.sh << 'EOF'
#!/bin/bash
cd /var/www/party-system

echo "🚀 启动党员管理系统（容器版）..."
echo "================================"

# 启动 Nginx
echo "📦 启动 Nginx..."
nginx

# 启动 Node.js 应用
echo "📦 启动 Node.js 应用..."
node server.js
EOF

chmod +x /var/www/party-system/start.sh

# 创建后台启动脚本
cat > /var/www/party-system/start-daemon.sh << 'EOF'
#!/bin/bash
cd /var/www/party-system

echo "🚀 后台启动党员管理系统..."

# 启动 Nginx
nginx

# 后台启动 Node.js 应用
nohup node server.js > /var/log/party-system.log 2>&1 &
echo $! > /var/run/party-system.pid

echo "✅ 服务已在后台启动"
echo "📍 访问地址: http://localhost"
echo "📊 查看日志: tail -f /var/log/party-system.log"
echo "🛑 停止服务: kill \$(cat /var/run/party-system.pid)"
EOF

chmod +x /var/www/party-system/start-daemon.sh

# 13. 设置权限
echo "🔐 设置文件权限..."
chown -R root:root /var/www/party-system
chmod -R 755 /var/www/party-system
chmod -R 777 /var/www/party-system/data
chmod -R 777 /var/www/party-system/uploads

# 14. 启动服务（容器版）
echo "🚀 启动服务..."

# 启动 Nginx
nginx

# 后台启动 Node.js 应用
cd /var/www/party-system
nohup node server.js > /var/log/party-system.log 2>&1 &
echo $! > /var/run/party-system.pid

sleep 3

# 15. 检查服务状态
echo "📊 检查服务状态..."

if curl -s http://localhost:3000/api/health >/dev/null; then
    echo "✅ Node.js 应用运行正常"
else
    echo "❌ Node.js 应用启动失败"
    echo "📊 查看日志:"
    tail -10 /var/log/party-system.log
fi

if curl -s http://localhost >/dev/null; then
    echo "✅ Nginx 服务运行正常"
else
    echo "❌ Nginx 服务启动失败"
fi

# 16. 显示部署信息
echo ""
echo "🎉 容器版部署完成！"
echo "================================"
echo "📍 访问地址: https://oazqwojhlejc.us-east-1.clawcloudrun.com"
echo "🔐 管理员密码: admin123"
echo "📁 项目目录: /var/www/party-system"
echo "📊 数据目录: /var/www/party-system/data"
echo ""
echo "🔧 管理命令:"
echo "  查看应用日志: tail -f /var/log/party-system.log"
echo "  重启应用: kill \$(cat /var/run/party-system.pid) && cd /var/www/party-system && nohup node server.js > /var/log/party-system.log 2>&1 &"
echo "  重启 Nginx: nginx -s reload"
echo "  后台启动: /var/www/party-system/start-daemon.sh"
echo "  前台启动: /var/www/party-system/start.sh"
echo ""
echo "📝 注意事项:"
echo "  1. 容器环境无 systemd，使用脚本管理服务"
echo "  2. 请及时修改管理员密码"
echo "  3. 定期备份 /var/www/party-system/data 目录"
echo ""
echo "✅ 系统已就绪，可以开始使用！"