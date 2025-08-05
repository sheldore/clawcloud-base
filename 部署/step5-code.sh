#!/bin/bash

# 步骤5：创建应用代码

echo "🚀 步骤5：创建应用代码"
echo "====================="

cd /root/apps/party-system

# 创建服务器文件
echo "📝 创建 server.js..."
cat > server.js << 'EOF'
const express = require('express');
const multer = require('multer');
const XLSX = require('xlsx');
const fs = require('fs');
const path = require('path');
const cors = require('cors');

const app = express();
const PORT = 3000;

app.use(cors());
app.use(express.json());
app.use(express.static('public'));

const upload = multer({ dest: 'uploads/' });

// 健康检查
app.get('/api/health', (req, res) => {
    res.json({ 
        status: 'ok', 
        message: '系统运行正常',
        timestamp: new Date().toISOString()
    });
});

// 单位列表
app.get('/api/units', (req, res) => {
    const units = [
        { name: '原煤队党支部', fullName: '原煤队党支部' },
        { name: '后勤中心党总支', fullName: '后勤中心党总支' },
        { name: '测试单位A', fullName: '测试单位A' },
        { name: '测试单位B', fullName: '测试单位B' }
    ];
    res.json({ success: true, data: units });
});

// 文件上传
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
        
        // 保存数据
        const dataFile = path.join('./data', `${unit}_${type}.json`);
        const saveData = {
            unit, type, data,
            filename: file.originalname,
            uploadTime: new Date().toISOString(),
            recordCount: data.length - 1
        };
        
        if (!fs.existsSync('./data')) {
            fs.mkdirSync('./data', { recursive: true });
        }
        
        fs.writeFileSync(dataFile, JSON.stringify(saveData, null, 2));
        
        // 清理临时文件
        try { fs.unlinkSync(file.path); } catch {}
        
        res.json({ 
            success: true, 
            message: '上传成功',
            recordCount: saveData.recordCount
        });
        
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 数据统计
app.get('/api/data/summary', (req, res) => {
    try {
        const dataDir = './data';
        if (!fs.existsSync(dataDir)) {
            return res.json({ success: true, data: {} });
        }
        
        const files = fs.readdirSync(dataDir);
        const summary = {};
        
        files.forEach(file => {
            if (file.endsWith('.json')) {
                try {
                    const data = JSON.parse(fs.readFileSync(path.join(dataDir, file), 'utf8'));
                    if (!summary[data.unit]) {
                        summary[data.unit] = {};
                    }
                    summary[data.unit][data.type] = data.recordCount;
                } catch {}
            }
        });
        
        res.json({ success: true, data: summary });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
});

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 党员管理系统启动成功`);
    console.log(`📍 访问地址: http://localhost:${PORT}`);
    console.log(`⏰ 启动时间: ${new Date().toLocaleString()}`);
});
EOF

echo "✅ server.js 创建完成"
echo "🎯 下一步：运行 ./step6-frontend.sh"