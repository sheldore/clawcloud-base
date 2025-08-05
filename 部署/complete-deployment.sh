#!/bin/bash

# 完整的一键部署脚本 - 党员管理系统
# 包含所有代码文件和配置
# 适用于 Ubuntu 20.04/22.04

echo "🚀 开始一键部署党员管理系统..."
echo "================================"

# 检查是否为 root 用户
if [ "$EUID" -ne 0 ]; then
    echo "❌ 请使用 root 用户运行此脚本"
    echo "使用命令: sudo bash complete-deployment.sh"
    exit 1
fi

# 1. 系统更新和基础环境
echo "📦 更新系统包..."
apt update -qq
apt upgrade -y -qq

# 安装必要的基础包
apt install -y curl wget gnupg2 software-properties-common nano htop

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
  "name": "party-system-complete",
  "version": "1.0.0",
  "description": "党员管理系统-完整版",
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
// 党员管理系统 - 完整服务器端代码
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
    adminPassword: 'admin123', // 请修改为安全密码
    dataDir: './data',
    maxFileSize: 10 * 1024 * 1024, // 10MB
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

// 文件锁机制
class FileLock {
    constructor() {
        this.locks = new Map();
    }
    
    async acquire(filePath) {
        const lockKey = path.resolve(filePath);
        while (this.locks.has(lockKey)) {
            await new Promise(resolve => setTimeout(resolve, 10));
        }
        this.locks.set(lockKey, true);
    }
    
    release(filePath) {
        const lockKey = path.resolve(filePath);
        this.locks.delete(lockKey);
    }
}

const fileLock = new FileLock();

// 安全读写文件
async function safeReadFile(filePath, defaultValue = null) {
    try {
        await fileLock.acquire(filePath);
        const data = await fs.readFile(filePath, 'utf8');
        return JSON.parse(data);
    } catch (error) {
        if (error.code === 'ENOENT') {
            return defaultValue;
        }
        throw error;
    } finally {
        fileLock.release(filePath);
    }
}

async function safeWriteFile(filePath, data) {
    try {
        await fileLock.acquire(filePath);
        await fs.writeFile(filePath, JSON.stringify(data, null, 2), 'utf8');
    } finally {
        fileLock.release(filePath);
    }
}

// 操作日志
async function logOperation(operation, user, data) {
    const logFile = path.join(CONFIG.dataDir, 'logs', 'operations.json');
    const logs = await safeReadFile(logFile, []);
    
    logs.push({
        timestamp: new Date().toISOString(),
        operation,
        user: user || 'anonymous',
        data,
        id: crypto.randomUUID()
    });
    
    if (logs.length > 1000) {
        logs.splice(0, logs.length - 1000);
    }
    
    await safeWriteFile(logFile, logs);
}

// API 路由

// 1. 管理员验证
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

// 2. 获取单位列表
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

// 3. 添加/更新单位
app.post('/api/units', async (req, res) => {
    try {
        const { units } = req.body;
        const unitsFile = path.join(CONFIG.dataDir, 'units.json');
        
        await safeWriteFile(unitsFile, units);
        await logOperation('update_units', req.ip, { count: units.length });
        
        res.json({ success: true, message: '单位列表更新成功' });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 4. 上传明细数据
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
        
        // 记录操作日志
        await logOperation('upload_data', req.ip, {
            unit,
            type,
            filename: file.originalname,
            recordCount: detailData.recordCount
        });
        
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

// 5. 获取汇总统计数据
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

// 6. 获取单位详细数据
app.get('/api/data/unit/:unit', async (req, res) => {
    try {
        const { unit } = req.params;
        const detailDir = path.join(CONFIG.dataDir, 'details', unit);
        
        const unitStats = {};
        const files = await fs.readdir(detailDir).catch(() => []);
        
        for (const file of files) {
            if (file.endsWith('.json')) {
                const type = file.replace('type', '').replace('.json', '');
                const detailFile = path.join(detailDir, file);
                const typeData = await safeReadFile(detailFile, null);
                
                if (typeData) {
                    unitStats[type] = typeData.data || [];
                }
            }
        }
        
        res.json({ success: true, data: unitStats });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 7. 导出汇总数据
app.get('/api/data/export', async (req, res) => {
    try {
        const summaryDir = path.join(CONFIG.dataDir, 'summary');
        const files = await fs.readdir(summaryDir).catch(() => []);
        
        const exportData = [];
        const headers = ['单位', '党员人数', '党委数', '党总支数', '党支部数', '入党申请人数', '发展党员数', '转入党员数', '转出党员数', '死亡党员数'];
        exportData.push(headers);
        
        let totals = [0, 0, 0, 0, 0, 0, 0, 0, 0];
        
        for (const file of files) {
            if (file.endsWith('.json')) {
                const unit = path.basename(file, '.json');
                const summaryFile = path.join(summaryDir, file);
                const unitData = await safeReadFile(summaryFile, {});
                
                const orgStats = analyzeOrganizationTypes(unitData['2'] || []);
                
                const row = [
                    unit,
                    unitData['1'] || 0,
                    orgStats.党委 || 0,
                    orgStats.党总支 || 0,
                    orgStats.党支部 || 0,
                    unitData['4'] || 0,
                    unitData['5'] || 0,
                    unitData['6'] || 0,
                    unitData['7'] || 0,
                    unitData['10'] || 0
                ];
                
                exportData.push(row);
                
                for (let i = 1; i < row.length; i++) {
                    totals[i - 1] += row[i] || 0;
                }
            }
        }
        
        exportData.push(['总计', ...totals]);
        
        const wb = XLSX.utils.book_new();
        const ws = XLSX.utils.aoa_to_sheet(exportData);
        XLSX.utils.book_append_sheet(wb, ws, '汇总统计');
        
        const buffer = XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
        
        res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        res.setHeader('Content-Disposition', `attachment; filename="汇总统计_${new Date().toISOString().split('T')[0]}.xlsx"`);
        res.send(buffer);
        
        await logOperation('export_data', req.ip, { recordCount: exportData.length - 2 });
        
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
        
        await safeWriteFile(summaryFile, unitStats);
    } catch (error) {
        console.error('更新汇总数据失败:', error);
    }
}

function analyzeOrganizationTypes(orgData) {
    const types = { 党委: 0, 党总支: 0, 党支部: 0 };
    
    if (Array.isArray(orgData)) {
        orgData.forEach(record => {
            const orgCategory = record[3] || '';
            
            if (typeof orgCategory === 'string') {
                if (/党委/.test(orgCategory)) {
                    types.党委++;
                } else if (/总/.test(orgCategory)) {
                    types.党总支++;
                } else {
                    types.党支部++;
                }
            }
        });
    }
    
    return types;
}

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 党员管理系统服务器启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
    console.log(`📁 数据目录: ${path.resolve(CONFIG.dataDir)}`);
    console.log(`🔐 管理员密码: ${CONFIG.adminPassword}`);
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
            <p>多用户协作版本</p>
        </header>

        <main>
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

            <!-- 第二步：基础数据上传 -->
            <section class="step-section">
                <h2>第二步：上传基础数据</h2>
                <div class="upload-section">
                    <div class="upload-item">
                        <h3>单机花名册</h3>
                        <input type="file" id="localDataFile" accept=".xlsx,.xls" />
                        <div class="file-status" id="localDataStatus">等待上传...</div>
                    </div>
                    <div class="upload-item">
                        <h3>全国花名册</h3>
                        <input type="file" id="nationalDataFile" accept=".xlsx,.xls" />
                        <div class="file-status" id="nationalDataStatus">等待上传...</div>
                    </div>
                </div>
            </section>

            <!-- 第三步：数据比对 -->
            <section class="step-section">
                <h2>第三步：数据比对</h2>
                <div class="compare-section">
                    <button id="compareBtn" class="btn btn-primary" disabled>开始比对</button>
                    <div class="compare-results" id="compareResults"></div>
                </div>
            </section>

            <!-- 第四步：明细数据上传 -->
            <section class="step-section">
                <h2>第四步：上传明细数据</h2>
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

            <!-- 第五步：数据统计与导出 -->
            <section class="step-section statistics">
                <h2>第五步：数据统计与导出</h2>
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
// 党员管理系统 - 多用户前端代码
class PartyDataManager {
    constructor() {
        this.currentUnit = '';
        this.localData = null;
        this.nationalData = null;
        this.isAdmin = false;
        this.adminToken = null;
        this.adminPassword = 'admin123';
        
        // API基础URL
        this.apiBaseUrl = '/api';

        window.partyDataManager = this;
        this.init();
    }

    async init() {
        this.bindEvents();
        await this.loadUnitsFromServer();
        this.restoreSessionState();
        
        setTimeout(() => {
            this.checkAdminPermission();
            this.updateStatistics();
        }, 100);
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
        this.setupFileUpload('localDataFile', 'localDataStatus');
        this.setupFileUpload('nationalDataFile', 'nationalDataStatus');
        this.setupFileUpload('partyMemberFile', 'partyMemberStatus', '1');
        this.setupFileUpload('partyOrgFile', 'partyOrgStatus', '2');
        this.setupFileUpload('applicantFile', 'applicantStatus', '4');

        // 比对按钮
        const compareBtn = document.getElementById('compareBtn');
        if (compareBtn) {
            compareBtn.addEventListener('click', () => this.compareData());
        }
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

    setupFileUpload(fileInputId, statusId, dataType = null) {
        const fileInput = document.getElementById(fileInputId);
        const statusDiv = document.getElementById(statusId);
        
        if (!fileInput || !statusDiv) return;

        fileInput.addEventListener('change', async (e) => {
            const file = e.target.files[0];
            if (!file) return;

            if (dataType) {
                // 明细数据上传
                await this.uploadDetailData(file, dataType, statusDiv);
            } else {
                // 基础数据处理
                await this.processBaseData(file, fileInputId, statusDiv);
            }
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

    async processBaseData(file, fileInputId, statusDiv) {
        try {
            statusDiv.textContent = '处理中...';
            statusDiv.className = 'file-status processing';

            const data = await this.readExcelFile(file);
            
            if (fileInputId === 'localDataFile') {
                this.localData = data;
                statusDiv.textContent = `已加载 ${data.length - 1} 条记录`;
            } else if (fileInputId === 'nationalDataFile') {
                this.nationalData = data;
                statusDiv.textContent = `已加载 ${data.length - 1} 条记录`;
            }

            statusDiv.className = 'file-status success';
            this.updateCompareButton();
        } catch (error) {
            statusDiv.textContent = `处理失败: ${error.message}`;
            statusDiv.className = 'file-status error';
        }
    }

    async readExcelFile(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = (e) => {
                try {
                    const data = new Uint8Array(e.target.result);
                    const workbook = XLSX.read(data, { type: 'array' });
                    const sheetName = workbook.SheetNames[0];
                    const worksheet = workbook.Sheets[sheetName];
                    const jsonData = XLSX.utils.sheet_to_json(worksheet, { header: 1 });
                    resolve(jsonData);
                } catch (error) {
                    reject(error);
                }
            };
            reader.onerror = () => reject(new Error('文件读取失败'));
            reader.readAsArrayBuffer(file);
        });
    }

    updateCompareButton() {
        const compareBtn = document.getElementById('compareBtn');
        if (compareBtn) {
            compareBtn.disabled = !(this.localData && this.nationalData);
        }
    }

    async compareData() {
        if (!this.localData || !this.nationalData) {
            this.showMessage('请先上传两个数据文件', 'error');
            return;
        }

        try {
            this.showProgress('数据比对中...', 0);

            // 简化的比对逻辑
            const localCount = this.localData.length - 1;
            const nationalCount = this.nationalData.length - 1;
            const difference = Math.abs(localCount - nationalCount);

            this.showProgress('比对完成', 100);

            const resultsDiv = document.getElementById('compareResults');
            if (resultsDiv) {
                resultsDiv.innerHTML = `
                    <div class="compare-result">
                        <h4>比对结果</h4>
                        <p>单机数据: ${localCount} 条</p>
                        <p>全国数据: ${nationalCount} 条</p>
                        <p>差异: ${difference} 条</p>
                        ${difference === 0 ? '<p class="success">✅ 数据一致</p>' : '<p class="warning">⚠️ 数据存在差异</p>'}
                    </div>
                `;
            }

            setTimeout(() => this.hideProgress(), 1000);
        } catch (error) {
            this.hideProgress();
            this.showMessage(`比对失败: ${error.message}`, 'error');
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

    checkAdminPermission() {
        const isAdmin = prompt('请输入管理员密码（可选，用于管理单位列表）:');
        if (isAdmin === this.adminPassword) {
            this.isAdmin = true;
            this.showMessage('管理员权限验证成功', 'success');
        }
    }

    showProgress(title, percent) {
        const overlay = document.getElementById('progressOverlay');
        const titleEl = document.getElementById('progressTitle');
        const fillEl = document.getElementById('progressFill');
        const textEl = document.getElementById('progressText');

        if (overlay && titleEl && fillEl && textEl) {
            titleEl.textContent = title;
            fillEl.style.width = `${percent}%`;
            textEl.textContent = `${percent}%`;
            overlay.style.display = 'flex';
        }
    }

    hideProgress() {
        const overlay = document.getElementById('progressOverlay');
        if (overlay) {
            overlay.style.display = 'none';
        }
    }

    showMessage(message, type = 'info') {
        // 简单的消息显示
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

// 初始化系统
document.addEventListener('DOMContentLoaded', () => {
    new PartyDataManager();
});
EOF

# 10. 创建 CSS 样式文件
echo "📝 创建 CSS 样式文件..."
cat > public/styles.css << 'EOF'
/* 党员管理系统样式 */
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

.unit-selection select {
    width: 100%;
    padding: 10px;
    font-size: 16px;
    border: 1px solid #ddd;
    border-radius: 4px;
    background: white;
}

.upload-section {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 20px;
}

.upload-item {
    padding: 15px;
    border: 1px solid #ddd;
    border-radius: 6px;
    background: white;
}

.upload-item h3 {
    margin-bottom: 10px;
    color: #333;
}

.upload-item input[type="file"] {
    width: 100%;
    padding: 8px;
    margin-bottom: 10px;
}

.file-status, .upload-status {
    padding: 5px 10px;
    border-radius: 4px;
    font-size: 14px;
    font-weight: bold;
}

.file-status.success, .upload-status.success {
    background: #d4edda;
    color: #155724;
    border: 1px solid #c3e6cb;
}

.file-status.error, .upload-status.error {
    background: #f8d7da;
    color: #721c24;
    border: 1px solid #f5c6cb;
}

.file-status.processing, .upload-status.uploading {
    background: #d1ecf1;
    color: #0c5460;
    border: 1px solid #bee5eb;
}

.compare-section {
    text-align: center;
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

.btn-primary:disabled {
    background: #ccc;
    cursor: not-allowed;
}

.btn-export {
    background: #28a745;
    color: white;
}

.btn-export:hover {
    background: #218838;
}

.compare-results {
    margin-top: 20px;
}

.compare-result {
    background: white;
    padding: 20px;
    border-radius: 6px;
    border: 1px solid #ddd;
}

.compare-result h4 {
    margin-bottom: 15px;
    color: #333;
}

.compare-result .success {
    color: #28a745;
    font-weight: bold;
}

.compare-result .warning {
    color: #ffc107;
    font-weight: bold;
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
    
    .upload-section {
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

# 11. 配置 Nginx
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

# 12. 创建系统服务
echo "📝 创建系统服务..."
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
Environment=PORT=3000

# 日志
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=party-system

[Install]
WantedBy=multi-user.target
EOF

# 13. 设置权限
echo "🔐 设置文件权限..."
chown -R root:root /var/www/party-system
chmod -R 755 /var/www/party-system
chmod -R 777 /var/www/party-system/data
chmod -R 777 /var/www/party-system/uploads

# 14. 启动服务
echo "🚀 启动服务..."
systemctl daemon-reload
systemctl enable party-system
systemctl start party-system
systemctl restart nginx

# 15. 检查服务状态
echo "📊 检查服务状态..."
sleep 3

if systemctl is-active --quiet party-system; then
    echo "✅ 党员管理系统服务运行正常"
else
    echo "❌ 党员管理系统服务启动失败"
    systemctl status party-system
fi

if systemctl is-active --quiet nginx; then
    echo "✅ Nginx 服务运行正常"
else
    echo "❌ Nginx 服务启动失败"
    systemctl status nginx
fi

# 16. 显示部署信息
echo ""
echo "🎉 部署完成！"
echo "================================"
echo "📍 访问地址: http://your-server-ip"
echo "🔐 管理员密码: admin123"
echo "📁 项目目录: /var/www/party-system"
echo "📊 数据目录: /var/www/party-system/data"
echo ""
echo "🔧 管理命令:"
echo "  查看服务状态: systemctl status party-system"
echo "  重启服务: systemctl restart party-system"
echo "  查看日志: journalctl -u party-system -f"
echo "  重启 Nginx: systemctl restart nginx"
echo ""
echo "📝 注意事项:"
echo "  1. 请及时修改管理员密码"
echo "  2. 定期备份 /var/www/party-system/data 目录"
echo "  3. 如需要域名访问，请配置 DNS 解析"
echo ""
echo "✅ 系统已就绪，可以开始使用！"