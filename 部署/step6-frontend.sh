#!/bin/bash

# 步骤6：创建前端页面

echo "🚀 步骤6：创建前端页面"
echo "====================="

cd /root/apps/party-system
mkdir -p public

echo "📝 创建前端页面..."
cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f0f2f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 30px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h1 { color: #d32f2f; text-align: center; margin-bottom: 30px; }
        .section { margin: 25px 0; padding: 20px; border: 1px solid #e0e0e0; border-radius: 6px; background: #fafafa; }
        .section h3 { color: #333; margin-bottom: 15px; }
        select, input[type="file"] { width: 100%; padding: 10px; margin: 8px 0; border: 1px solid #ddd; border-radius: 4px; }
        button { background: #1976d2; color: white; padding: 12px 24px; border: none; border-radius: 4px; cursor: pointer; font-size: 14px; }
        button:hover { background: #1565c0; }
        .status { padding: 12px; margin: 10px 0; border-radius: 4px; font-weight: 500; }
        .success { background: #e8f5e8; color: #2e7d32; border: 1px solid #c8e6c9; }
        .error { background: #ffebee; color: #c62828; border: 1px solid #ffcdd2; }
        .stats { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 15px; margin: 20px 0; }
        .stat-card { background: linear-gradient(135deg, #1976d2, #42a5f5); color: white; padding: 20px; border-radius: 8px; text-align: center; }
        .stat-number { font-size: 2.2em; font-weight: bold; margin-bottom: 5px; }
        .stat-label { font-size: 0.9em; opacity: 0.9; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>

        <div class="section">
            <h3>🔍 系统状态</h3>
            <button onclick="checkHealth()">检查系统状态</button>
            <div id="healthStatus" class="status">点击检查系统状态</div>
        </div>

        <div class="section">
            <h3>🏢 选择单位</h3>
            <select id="unitSelect">
                <option value="">请选择单位</option>
            </select>
        </div>

        <div class="section">
            <h3>📤 数据上传</h3>
            <div style="margin-bottom: 15px;">
                <label><strong>党员数据:</strong></label>
                <input type="file" id="partyMemberFile" accept=".xlsx,.xls" />
                <div id="partyMemberStatus" class="status">等待上传</div>
            </div>
            <div style="margin-bottom: 15px;">
                <label><strong>党组织数据:</strong></label>
                <input type="file" id="partyOrgFile" accept=".xlsx,.xls" />
                <div id="partyOrgStatus" class="status">等待上传</div>
            </div>
            <div>
                <label><strong>申请人数据:</strong></label>
                <input type="file" id="applicantFile" accept=".xlsx,.xls" />
                <div id="applicantStatus" class="status">等待上传</div>
            </div>
        </div>

        <div class="section">
            <h3>📊 数据统计</h3>
            <div id="statsSummary">请先选择单位并上传数据</div>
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
            })
            .catch(err => console.error('加载单位失败:', err));

        // 单位选择事件
        document.getElementById('unitSelect').addEventListener('change', (e) => {
            currentUnit = e.target.value;
            updateStatistics();
        });

        // 文件上传处理
        ['partyMemberFile', 'partyOrgFile', 'applicantFile'].forEach((id, index) => {
            document.getElementById(id).addEventListener('change', async (e) => {
                const file = e.target.files[0];
                const statusId = id.replace('File', 'Status');
                const status = document.getElementById(statusId);
                
                if (!file || !currentUnit) {
                    status.textContent = '请先选择单位和文件';
                    status.className = 'status error';
                    return;
                }
                
                const formData = new FormData();
                formData.append('file', file);
                formData.append('unit', currentUnit);
                formData.append('type', String(index + 1));
                
                try {
                    status.textContent = '正在上传...';
                    status.className = 'status';
                    
                    const response = await fetch('/api/data/upload', {
                        method: 'POST',
                        body: formData
                    });
                    
                    const result = await response.json();
                    
                    if (result.success) {
                        status.textContent = `✅ 上传成功 (${result.recordCount} 条记录)`;
                        status.className = 'status success';
                        updateStatistics();
                    } else {
                        status.textContent = `❌ 上传失败: ${result.message}`;
                        status.className = 'status error';
                    }
                } catch (error) {
                    status.textContent = `❌ 上传失败: ${error.message}`;
                    status.className = 'status error';
                }
            });
        });

        // 检查系统健康状态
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

        // 更新统计数据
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
                                <div class="stat-number">${unitData['1'] || 0}</div>
                                <div class="stat-label">党员人数</div>
                            </div>
                            <div class="stat-card">
                                <div class="stat-number">${unitData['2'] || 0}</div>
                                <div class="stat-label">党组织数</div>
                            </div>
                            <div class="stat-card">
                                <div class="stat-number">${unitData['4'] || 0}</div>
                                <div class="stat-label">申请人数</div>
                            </div>
                        </div>
                    `;
                }
            } catch (error) {
                console.error('获取统计数据失败:', error);
            }
        }
    </script>
</body>
</html>
EOF

echo "✅ 前端页面创建完成"
echo "🎯 下一步：运行 ./step7-autostart.sh"