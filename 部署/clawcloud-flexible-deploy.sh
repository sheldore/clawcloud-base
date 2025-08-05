#!/bin/bash

# ClawCloud 灵活部署脚本
# 支持 club 用户和 root 用户环境

echo "🚀 开始 ClawCloud 灵活部署..."
echo "================================"

# 检测当前用户和环境
CURRENT_USER=$(whoami)
echo "👤 当前用户: $CURRENT_USER"

# 根据用户设置不同的配置
if [ "$CURRENT_USER" = "root" ]; then
    echo "✅ 检测到 root 用户环境 (推荐)"
    BASE_DIR="/root/apps"
    PERSISTENT_DIR="/root"
    USE_SUDO=""
    NGINX_CONFIG_DIR="/etc/nginx"
    SYSTEMCTL_AVAILABLE=true
elif [ "$CURRENT_USER" = "club" ]; then
    echo "⚠️  检测到 club 用户环境"
    BASE_DIR="/home/club/apps"
    PERSISTENT_DIR="/home/club"
    USE_SUDO="sudo"
    NGINX_CONFIG_DIR="/etc/nginx"
    SYSTEMCTL_AVAILABLE=true
    
    echo "💡 建议切换到 root 用户获得完整权限:"
    echo "   sudo su -"
    echo "   然后重新运行此脚本"
    echo ""
    read -p "是否继续在 club 用户下部署? (y/N): " continue_club
    if [[ ! "$continue_club" =~ ^[Yy]$ ]]; then
        echo "请切换到 root 用户后重新运行"
        exit 1
    fi
else
    echo "❌ 未知用户环境: $CURRENT_USER"
    exit 1
fi

echo "📁 应用目录: $BASE_DIR"
echo "💾 持久化目录: $PERSISTENT_DIR"

# 1. 检查和安装依赖
install_dependencies() {
    echo "📦 检查和安装依赖..."
    
    # 更新包列表
    $USE_SUDO apt update -qq
    
    # 检查 Node.js
    if ! command -v node >/dev/null 2>&1; then
        echo "📦 安装 Node.js..."
        curl -fsSL https://deb.nodesource.com/setup_18.x | $USE_SUDO bash -
        $USE_SUDO apt install -y nodejs
    fi
    
    echo "✅ Node.js: $(node --version)"
    echo "✅ npm: $(npm --version)"
    
    # 检查 Nginx
    if ! command -v nginx >/dev/null 2>&1; then
        echo "📦 安装 Nginx..."
        $USE_SUDO apt install -y nginx
    fi
    
    echo "✅ Nginx 已安装"
}

# 2. 创建目录结构
setup_directories() {
    echo "📁 创建目录结构..."
    
    mkdir -p $BASE_DIR/{party-system,blog,api-service,admin,shared}
    mkdir -p $BASE_DIR/shared/{uploads,logs,backups,static,home}
    
    # 为每个应用创建子目录
    for app in party-system blog api-service admin; do
        mkdir -p $BASE_DIR/$app/{public,data,uploads,logs,config}
    done
    
    echo "✅ 目录结构创建完成"
}

# 3. 配置 Nginx
setup_nginx() {
    echo "📝 配置 Nginx..."
    
    # 创建 Nginx 配置
    $USE_SUDO tee $NGINX_CONFIG_DIR/sites-available/multi-app > /dev/null << EOF
# ClawCloud 多应用配置

server {
    listen 80;
    server_name _;
    
    # 应用导航主页
    location = / {
        return 301 /home/;
    }
    
    location /home/ {
        alias $BASE_DIR/shared/home/;
        try_files \$uri \$uri/ /index.html;
        index index.html;
    }
    
    # 党员管理系统
    location /party/ {
        proxy_pass http://localhost:3000/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
    }
    
    # 博客应用
    location /blog/ {
        proxy_pass http://localhost:3001/;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
    
    # API 服务
    location /api-service/ {
        proxy_pass http://localhost:3002/;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
    
    # 管理面板
    location /admin/ {
        proxy_pass http://localhost:9000/;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    }
    
    # 共享静态资源
    location /shared/ {
        root $BASE_DIR;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    
    client_max_body_size 100M;
    
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header X-Content-Type-Options "nosniff" always;
}
EOF

    # 启用站点
    $USE_SUDO ln -sf $NGINX_CONFIG_DIR/sites-available/multi-app $NGINX_CONFIG_DIR/sites-enabled/
    $USE_SUDO rm -f $NGINX_CONFIG_DIR/sites-enabled/default
    
    # 测试配置
    $USE_SUDO nginx -t
    
    echo "✅ Nginx 配置完成"
}

# 4. 创建应用管理脚本
create_app_manager() {
    echo "📝 创建应用管理脚本..."
    
    cat > $BASE_DIR/app-manager.sh << EOF
#!/bin/bash

# ClawCloud 应用管理器 - 适配 $CURRENT_USER 用户

APP_DIR="$BASE_DIR"
LOG_DIR="$BASE_DIR/shared/logs"
CURRENT_USER="$CURRENT_USER"
USE_SUDO="$USE_SUDO"

show_usage() {
    echo "用法: \$0 {start|stop|restart|status|list} [app_name]"
    echo ""
    echo "命令:"
    echo "  start [app]     - 启动应用"
    echo "  stop [app]      - 停止应用"
    echo "  restart [app]   - 重启应用"
    echo "  status          - 查看所有应用状态"
    echo "  list            - 列出所有应用"
    echo ""
    echo "可用应用:"
    echo "  party-system    - 党员管理系统 (端口 3000)"
    echo "  blog           - 博客系统 (端口 3001)"
    echo "  api-service    - API服务 (端口 3002)"
    echo "  admin          - 管理面板 (端口 9000)"
}

start_app() {
    local app_name=\$1
    local port=""
    
    case \$app_name in
        "party-system") port=3000 ;;
        "blog") port=3001 ;;
        "api-service") port=3002 ;;
        "admin") port=9000 ;;
        *) echo "❌ 未知应用: \$app_name"; return 1 ;;
    esac
    
    local pid_file="/tmp/\${app_name}.pid"
    
    if [ -f "\$pid_file" ] && kill -0 \$(cat \$pid_file) 2>/dev/null; then
        echo "✅ \$app_name 已在运行"
        return 0
    fi
    
    if [ -f "\$APP_DIR/\$app_name/server.js" ]; then
        echo "🚀 启动 \$app_name (端口 \$port)..."
        cd "\$APP_DIR/\$app_name"
        nohup node server.js > "\$LOG_DIR/\${app_name}.log" 2>&1 &
        echo \$! > "\$pid_file"
        echo "✅ \$app_name 启动成功"
    else
        echo "❌ \$app_name 应用文件不存在"
        return 1
    fi
}

stop_app() {
    local app_name=\$1
    local pid_file="/tmp/\${app_name}.pid"
    
    if [ -f "\$pid_file" ]; then
        local pid=\$(cat \$pid_file)
        if kill -0 \$pid 2>/dev/null; then
            echo "🛑 停止 \$app_name..."
            kill \$pid
            rm -f "\$pid_file"
            echo "✅ \$app_name 已停止"
        else
            echo "⚠️  \$app_name 进程不存在，清理PID文件"
            rm -f "\$pid_file"
        fi
    else
        echo "⚠️  \$app_name 未运行"
    fi
}

show_status() {
    echo "📊 应用状态 (用户: \$CURRENT_USER):"
    echo "================================"
    
    for app in party-system blog api-service admin; do
        local pid_file="/tmp/\${app}.pid"
        if [ -f "\$pid_file" ] && kill -0 \$(cat \$pid_file) 2>/dev/null; then
            local pid=\$(cat \$pid_file)
            echo "✅ \$app: 运行中 (PID: \$pid)"
        else
            echo "❌ \$app: 已停止"
        fi
    done
    
    echo ""
    echo "🌐 Nginx状态:"
    if pgrep nginx >/dev/null; then
        echo "✅ Nginx: 运行中"
    else
        echo "❌ Nginx: 已停止"
    fi
    
    echo ""
    echo "🔗 访问地址:"
    echo "  WebSSH: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
    echo "  文件服务: https://pbphpdvftyh.us-east-1.clawcloudrun.com"
    echo "  应用导航: http://localhost/home/"
    echo ""
    echo "📁 应用目录: \$APP_DIR"
    echo "📊 日志目录: \$LOG_DIR"
}

case "\$1" in
    start)
        if [ -z "\$2" ]; then
            echo "🚀 启动所有应用..."
            for app in party-system blog api-service admin; do
                if [ -d "\$APP_DIR/\$app" ]; then
                    start_app \$app
                fi
            done
        else
            start_app \$2
        fi
        ;;
    stop)
        if [ -z "\$2" ]; then
            echo "🛑 停止所有应用..."
            for app in party-system blog api-service admin; do
                stop_app \$app
            done
        else
            stop_app \$2
        fi
        ;;
    restart)
        if [ -z "\$2" ]; then
            echo "🔄 重启所有应用..."
            \$0 stop
            sleep 2
            \$0 start
        else
            stop_app \$2
            sleep 1
            start_app \$2
        fi
        ;;
    status)
        show_status
        ;;
    list)
        echo "📋 已安装的应用:"
        for app in party-system blog api-service admin; do
            if [ -d "\$APP_DIR/\$app" ]; then
                echo "✅ \$app"
            else
                echo "❌ \$app (未安装)"
            fi
        done
        ;;
    *)
        show_usage
        exit 1
        ;;
esac
EOF

    chmod +x $BASE_DIR/app-manager.sh
    
    # 创建全局链接
    if [ "$CURRENT_USER" = "root" ]; then
        ln -sf $BASE_DIR/app-manager.sh /usr/local/bin/app-manager
    else
        echo "alias app-manager='$BASE_DIR/app-manager.sh'" >> ~/.bashrc
    fi
    
    echo "✅ 应用管理脚本创建完成"
}

# 5. 部署党员管理系统
deploy_party_system() {
    echo "📝 部署党员管理系统..."
    
    cd $BASE_DIR/party-system
    
    # 创建 package.json
    cat > package.json << 'EOF'
{
  "name": "party-system-clawcloud",
  "version": "1.0.0",
  "description": "党员管理系统-ClawCloud版",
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

    # 安装依赖
    npm install --production --no-optional
    
    # 创建简化的服务器文件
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
        environment: 'ClawCloud',
        user: process.env.USER || 'unknown'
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
    console.log(`🌐 ClawCloud环境`);
    console.log(`👤 运行用户: ${process.env.USER || 'unknown'}`);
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
EOF

    # 创建简化的前端文件
    mkdir -p public
    cat > public/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>党员管理系统 - ClawCloud</title>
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
        .clawcloud-info { background: #e3f2fd; padding: 15px; border-radius: 8px; margin-bottom: 20px; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>🏛️ 党员管理系统</h1>
            <p>ClawCloud 灵活部署版本</p>
        </header>

        <div class="clawcloud-info">
            <h3>🌐 ClawCloud 环境信息</h3>
            <p>WebSSH: <a href="https://nhhkgacxhziv.us-east-1.clawcloudrun.com" target="_blank">访问终端 (club用户)</a></p>
            <p>文件服务: <a href="https://pbphpdvftyh.us-east-1.clawcloudrun.com" target="_blank">文件管理</a></p>
            <p>建议使用 ClawCloud 终端的 root 用户进行管理</p>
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
                
                status.textContent = `✅ ${result.message} (${result.environment}, 用户: ${result.user})`;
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

    echo "✅ 党员管理系统部署完成"
}

# 6. 创建导航主页
create_home_page() {
    echo "📝 创建导航主页..."
    
    cat > $BASE_DIR/shared/home/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>ClawCloud 多应用导航</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { 
            font-family: 'Microsoft YaHei', Arial, sans-serif; 
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .container { 
            max-width: 1000px; 
            margin: 0 auto; 
            padding: 40px 20px;
            background: white;
            border-radius: 15px;
            box-shadow: 0 20px 40px rgba(0,0,0,0.1);
        }
        .header { 
            text-align: center; 
            margin-bottom: 40px; 
            padding-bottom: 20px;
            border-bottom: 2px solid #eee;
        }
        .header h1 { 
            color: #2c3e50; 
            font-size: 2.5em; 
            margin-bottom: 10px;
            font-weight: 300;
        }
        .clawcloud-info {
            background: linear-gradient(135deg, #e3f2fd 0%, #bbdefb 100%);
            padding: 20px;
            border-radius: 12px;
            margin-bottom: 30px;
            text-align: center;
        }
        .clawcloud-info h3 {
            color: #1976d2;
            margin-bottom: 15px;
        }
        .clawcloud-links {
            display: flex;
            justify-content: center;
            gap: 20px;
            flex-wrap: wrap;
        }
        .clawcloud-link {
            display: inline-block;
            padding: 10px 20px;
            background: #1976d2;
            color: white;
            text-decoration: none;
            border-radius: 25px;
            transition: all 0.3s ease;
        }
        .clawcloud-link:hover {
            background: #1565c0;
            transform: scale(1.05);
        }
        .apps-grid { 
            display: grid; 
            grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); 
            gap: 25px; 
        }
        .app-card { 
            background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
            padding: 30px; 
            border-radius: 12px; 
            text-align: center; 
            transition: all 0.3s ease;
            border: 1px solid #dee2e6;
        }
        .app-card:hover { 
            transform: translateY(-5px); 
            box-shadow: 0 15px 30px rgba(0,0,0,0.15);
        }
        .app-icon { 
            font-size: 3em; 
            margin-bottom: 15px; 
            display: block;
        }
        .app-card h3 { 
            color: #2c3e50; 
            margin-bottom: 10px; 
            font-size: 1.3em;
        }
        .app-card p { 
            color: #6c757d; 
            margin-bottom: 20px; 
            line-height: 1.5;
        }
        .app-link { 
            display: inline-block;
            padding: 12px 25px; 
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white; 
            text-decoration: none; 
            border-radius: 25px; 
            transition: all 0.3s ease;
            font-weight: 500;
        }
        .app-link:hover { 
            transform: scale(1.05);
            box-shadow: 0 5px 15px rgba(102, 126, 234, 0.4);
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🏠 ClawCloud 多应用中心</h1>
            <p>灵活部署版本 - 支持多用户环境</p>
        </div>

        <div class="clawcloud-info">
            <h3>🌐 ClawCloud 服务</h3>
            <div class="clawcloud-links">
                <a href="https://nhhkgacxhziv.us-east-1.clawcloudrun.com" target="_blank" class="clawcloud-link">
                    🖥️ WebSSH (club用户)
                </a>
                <a href="https://pbphpdvftyh.us-east-1.clawcloudrun.com" target="_blank" class="clawcloud-link">
                    📁 文件管理
                </a>
            </div>
            <p style="margin-top: 15px; color: #666;">
                💡 建议使用 ClawCloud 终端的 root 用户进行系统管理
            </p>
        </div>

        <div class="apps-grid">
            <div class="app-card">
                <span class="app-icon">🏛️</span>
                <h3>党员管理系统</h3>
                <p>多用户协作的党员信息管理平台，支持数据上传、统计分析和导出功能</p>
                <a href="/party/" class="app-link">进入系统</a>
            </div>

            <div class="app-card">
                <span class="app-icon">📝</span>
                <h3>博客系统</h3>
                <p>个人博客平台，支持文章发布、分类管理和评论功能</p>
                <a href="/blog/" class="app-link">访问博客</a>
            </div>

            <div class="app-card">
                <span class="app-icon">🚀</span>
                <h3>API 服务</h3>
                <p>RESTful API 服务，提供数据接口和第三方集成功能</p>
                <a href="/api-service/" class="app-link">API 文档</a>
            </div>

            <div class="app-card">
                <span class="app-icon">🎛️</span>
                <h3>管理面板</h3>
                <p>系统管理控制台，监控所有应用状态和系统资源</p>
                <a href="/admin/" class="app-link">管理面板</a>
            </div>
        </div>
    </div>
</body>
</html>
EOF

    echo "✅ 导航主页创建完成"
}

# 7. 主执行函数
main() {
    install_dependencies
    setup_directories
    setup_nginx
    create_app_manager
    deploy_party_system
    create_home_page
    
    # 启动 Nginx
    $USE_SUDO systemctl start nginx
    $USE_SUDO systemctl enable nginx
    
    echo ""
    echo "🎉 ClawCloud 灵活部署完成！"
    echo "================================"
    echo "👤 部署用户: $CURRENT_USER"
    echo "📁 应用目录: $BASE_DIR"
    echo ""
    echo "🌐 访问地址:"
    echo "  WebSSH: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
    echo "  文件服务: https://pbphpdvftyh.us-east-1.clawcloudrun.com"
    echo "  应用导航: http://localhost/home/"
    echo "  党员系统: http://localhost/party/"
    echo ""
    echo "🔧 管理命令:"
    if [ "$CURRENT_USER" = "root" ]; then
        echo "  应用管理: app-manager {start|stop|restart|status}"
    else
        echo "  应用管理: $BASE_DIR/app-manager.sh {start|stop|restart|status}"
        echo "  或者: source ~/.bashrc && app-manager {start|stop|restart|status}"
    fi
    echo ""
    echo "📋 下一步:"
    echo "  1. 启动应用: app-manager start"
    echo "  2. 查看状态: app-manager status"
    echo "  3. 通过 WebSSH 或 ClawCloud 终端管理"
    echo ""
    echo "✅ 系统已就绪！"
}

# 运行主函数
main