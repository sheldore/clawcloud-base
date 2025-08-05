#!/bin/bash

# 多应用部署架构设置脚本
# 为主机 111.67.195.31 设计的多应用管理方案

echo "🏗️ 开始设置多应用架构..."
echo "================================"

# 配置信息
HOST_IP="111.67.195.31"
BASE_DIR="/var/www"
NGINX_CONF_DIR="/etc/nginx/sites-available"
NGINX_ENABLED_DIR="/etc/nginx/sites-enabled"

# 1. 创建多应用目录结构
setup_directory_structure() {
    echo "📁 创建多应用目录结构..."
    
    # 主应用目录
    mkdir -p $BASE_DIR/{party-system,app2,app3,shared}
    
    # 共享资源目录
    mkdir -p $BASE_DIR/shared/{uploads,logs,backups,ssl}
    
    # 应用特定目录
    mkdir -p $BASE_DIR/party-system/{public,data,uploads,logs}
    mkdir -p $BASE_DIR/app2/{public,data,uploads,logs}
    mkdir -p $BASE_DIR/app3/{public,data,uploads,logs}
    
    # 管理脚本目录
    mkdir -p /usr/local/bin/multi-app
    
    echo "✅ 目录结构创建完成"
}

# 2. 配置Nginx反向代理
setup_nginx_proxy() {
    echo "📝 配置Nginx多应用反向代理..."
    
    # 主配置文件
    cat > $NGINX_CONF_DIR/multi-app-proxy << 'NGINX_EOF'
# 多应用反向代理配置

# 党员管理系统 - 端口 3000
server {
    listen 80;
    server_name 111.67.195.31;
    
    # 主页 - 显示应用导航
    location = / {
        return 301 /home/;
    }
    
    # 应用导航页面
    location /home/ {
        alias /var/www/shared/home/;
        try_files $uri $uri/ /index.html;
        index index.html;
    }
    
    # 党员管理系统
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
    
    # 应用2 - 通过路径访问
    location /app2/ {
        proxy_pass http://localhost:3001/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    # 应用3 - 通过路径访问
    location /app3/ {
        proxy_pass http://localhost:3002/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    # 共享静态资源
    location /shared/ {
        root /var/www;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    
    # 管理面板
    location /admin/ {
        proxy_pass http://localhost:9000/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        
        # 基础认证（可选）
        # auth_basic "Admin Area";
        # auth_basic_user_file /etc/nginx/.htpasswd;
    }
    
    # 文件上传大小限制
    client_max_body_size 100M;
    
    # 安全头
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header X-Content-Type-Options "nosniff" always;
}

# 基于子域名的配置（如果需要）
# server {
#     listen 80;
#     server_name app2.111.67.195.31;
#     
#     location / {
#         proxy_pass http://localhost:3001;
#         # ... 其他配置
#     }
# }
NGINX_EOF

    # 启用配置
    ln -sf $NGINX_CONF_DIR/multi-app-proxy $NGINX_ENABLED_DIR/
    rm -f $NGINX_ENABLED_DIR/default
    
    echo "✅ Nginx配置完成"
}

# 3. 创建应用管理脚本
create_app_manager() {
    echo "📝 创建应用管理脚本..."
    
    # 主管理脚本
    cat > /usr/local/bin/multi-app/app-manager.sh << 'MANAGER_EOF'
#!/bin/bash

# 多应用管理器

APP_DIR="/var/www"
LOG_DIR="/var/log"

show_usage() {
    echo "用法: $0 {start|stop|restart|status|list|deploy} [app_name]"
    echo ""
    echo "命令:"
    echo "  start [app]     - 启动应用（不指定则启动所有）"
    echo "  stop [app]      - 停止应用（不指定则停止所有）"
    echo "  restart [app]   - 重启应用"
    echo "  status          - 查看所有应用状态"
    echo "  list            - 列出所有应用"
    echo "  deploy <app>    - 部署新应用"
    echo ""
    echo "应用列表:"
    echo "  party-system    - 党员管理系统 (端口 3000)"
    echo "  app2           - 应用2 (端口 3001)"
    echo "  app3           - 应用3 (端口 3002)"
    echo "  admin          - 管理面板 (端口 9000)"
}

start_app() {
    local app_name=$1
    local port=""
    
    case $app_name in
        "party-system")
            port=3000
            ;;
        "app2")
            port=3001
            ;;
        "app3")
            port=3002
            ;;
        "admin")
            port=9000
            ;;
        *)
            echo "❌ 未知应用: $app_name"
            return 1
            ;;
    esac
    
    if [ -f "/var/run/${app_name}.pid" ] && kill -0 $(cat /var/run/${app_name}.pid) 2>/dev/null; then
        echo "✅ $app_name 已在运行"
        return 0
    fi
    
    if [ -f "$APP_DIR/$app_name/server.js" ]; then
        echo "🚀 启动 $app_name (端口 $port)..."
        cd "$APP_DIR/$app_name"
        nohup node server.js > "$LOG_DIR/${app_name}.log" 2>&1 &
        echo $! > "/var/run/${app_name}.pid"
        echo "✅ $app_name 启动成功"
    else
        echo "❌ $app_name 应用文件不存在"
        return 1
    fi
}

stop_app() {
    local app_name=$1
    
    if [ -f "/var/run/${app_name}.pid" ]; then
        local pid=$(cat /var/run/${app_name}.pid)
        if kill -0 $pid 2>/dev/null; then
            echo "🛑 停止 $app_name..."
            kill $pid
            rm -f "/var/run/${app_name}.pid"
            echo "✅ $app_name 已停止"
        else
            echo "⚠️  $app_name 进程不存在，清理PID文件"
            rm -f "/var/run/${app_name}.pid"
        fi
    else
        echo "⚠️  $app_name 未运行"
    fi
}

show_status() {
    echo "📊 应用状态:"
    echo "================================"
    
    for app in party-system app2 app3 admin; do
        if [ -f "/var/run/${app}.pid" ] && kill -0 $(cat /var/run/${app}.pid) 2>/dev/null; then
            local pid=$(cat /var/run/${app}.pid)
            echo "✅ $app: 运行中 (PID: $pid)"
        else
            echo "❌ $app: 已停止"
        fi
    done
    
    echo ""
    echo "🌐 Nginx状态:"
    if pgrep nginx >/dev/null; then
        echo "✅ Nginx: 运行中"
    else
        echo "❌ Nginx: 已停止"
    fi
}

case "$1" in
    start)
        if [ -z "$2" ]; then
            echo "🚀 启动所有应用..."
            for app in party-system app2 app3; do
                if [ -d "$APP_DIR/$app" ]; then
                    start_app $app
                fi
            done
        else
            start_app $2
        fi
        ;;
    stop)
        if [ -z "$2" ]; then
            echo "🛑 停止所有应用..."
            for app in party-system app2 app3 admin; do
                stop_app $app
            done
        else
            stop_app $2
        fi
        ;;
    restart)
        if [ -z "$2" ]; then
            echo "🔄 重启所有应用..."
            $0 stop
            sleep 2
            $0 start
        else
            stop_app $2
            sleep 1
            start_app $2
        fi
        ;;
    status)
        show_status
        ;;
    list)
        echo "📋 已安装的应用:"
        for app in party-system app2 app3 admin; do
            if [ -d "$APP_DIR/$app" ]; then
                echo "✅ $app"
            else
                echo "❌ $app (未安装)"
            fi
        done
        ;;
    *)
        show_usage
        exit 1
        ;;
esac
MANAGER_EOF

    chmod +x /usr/local/bin/multi-app/app-manager.sh
    ln -sf /usr/local/bin/multi-app/app-manager.sh /usr/local/bin/app-manager
    
    echo "✅ 应用管理脚本创建完成"
}

# 4. 创建应用模板
create_app_template() {
    echo "📝 创建应用模板..."
    
    cat > /usr/local/bin/multi-app/app-template.js << 'TEMPLATE_EOF'
// 应用模板 - 可复制此文件创建新应用

const express = require('express');
const path = require('path');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3001; // 根据应用修改端口
const APP_NAME = process.env.APP_NAME || 'App Template';

// 中间件
app.use(cors());
app.use(express.json());
app.use(express.static('public'));

// 基础路由
app.get('/api/health', (req, res) => {
    res.json({
        status: 'ok',
        app: APP_NAME,
        timestamp: new Date().toISOString(),
        uptime: process.uptime()
    });
});

app.get('/api/info', (req, res) => {
    res.json({
        name: APP_NAME,
        version: '1.0.0',
        port: PORT,
        environment: process.env.NODE_ENV || 'development'
    });
});

// 默认页面
app.get('/', (req, res) => {
    res.send(`
        <!DOCTYPE html>
        <html>
        <head>
            <title>${APP_NAME}</title>
            <style>
                body { font-family: Arial, sans-serif; margin: 40px; }
                .container { max-width: 800px; margin: 0 auto; }
                .status { padding: 20px; background: #f0f8ff; border-radius: 8px; }
            </style>
        </head>
        <body>
            <div class="container">
                <h1>🚀 ${APP_NAME}</h1>
                <div class="status">
                    <h3>应用状态</h3>
                    <p>✅ 应用运行正常</p>
                    <p>📍 端口: ${PORT}</p>
                    <p>⏰ 启动时间: ${new Date().toISOString()}</p>
                </div>
                <h3>API接口</h3>
                <ul>
                    <li><a href="/api/health">健康检查</a></li>
                    <li><a href="/api/info">应用信息</a></li>
                </ul>
            </div>
        </body>
        </html>
    `);
});

// 启动服务器
app.listen(PORT, () => {
    console.log(`🚀 ${APP_NAME} 启动成功`);
    console.log(`📍 服务地址: http://localhost:${PORT}`);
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
TEMPLATE_EOF

    echo "✅ 应用模板创建完成"
}

# 5. 创建快速部署脚本
create_quick_deploy() {
    echo "📝 创建快速部署脚本..."
    
    cat > /usr/local/bin/multi-app/quick-deploy.sh << 'DEPLOY_EOF'
#!/bin/bash

# 快速部署新应用脚本

if [ -z "$1" ]; then
    echo "用法: $0 <app_name> [port]"
    echo "示例: $0 my-app 3001"
    exit 1
fi

APP_NAME=$1
PORT=${2:-3001}
APP_DIR="/var/www/$APP_NAME"

echo "🚀 快速部署应用: $APP_NAME"
echo "================================"

# 创建应用目录
mkdir -p $APP_DIR/{public,data,uploads,logs}
cd $APP_DIR

# 创建package.json
cat > package.json << EOF
{
  "name": "$APP_NAME",
  "version": "1.0.0",
  "description": "快速部署的应用",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "dev": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "cors": "^2.8.5"
  }
}
EOF

# 复制应用模板
cp /usr/local/bin/multi-app/app-template.js server.js

# 修改端口
sed -i "s/const PORT = process.env.PORT || 3001;/const PORT = process.env.PORT || $PORT;/" server.js
sed -i "s/const APP_NAME = process.env.APP_NAME || 'App Template';/const APP_NAME = process.env.APP_NAME || '$APP_NAME';/" server.js

# 安装依赖
if command -v npm >/dev/null; then
    npm install --production
    echo "✅ 依赖安装完成"
else
    echo "⚠️  npm未安装，请手动安装依赖"
fi

# 设置权限
chown -R root:root $APP_DIR
chmod -R 755 $APP_DIR

echo "✅ 应用 $APP_NAME 部署完成"
echo "📍 应用目录: $APP_DIR"
echo "📍 访问地址: http://111.67.195.31/$APP_NAME/"
echo ""
echo "🔧 管理命令:"
echo "  启动应用: app-manager start $APP_NAME"
echo "  停止应用: app-manager stop $APP_NAME"
echo "  查看状态: app-manager status"
DEPLOY_EOF

    chmod +x /usr/local/bin/multi-app/quick-deploy.sh
    ln -sf /usr/local/bin/multi-app/quick-deploy.sh /usr/local/bin/quick-deploy
    
    echo "✅ 快速部署脚本创建完成"
}

# 6. 创建监控面板
create_admin_panel() {
    echo "📝 创建管理面板..."
    
    mkdir -p $BASE_DIR/admin/public
    cd $BASE_DIR/admin
    
    # 创建管理面板的package.json
    cat > package.json << 'ADMIN_PKG_EOF'
{
  "name": "multi-app-admin",
  "version": "1.0.0",
  "description": "多应用管理面板",
  "main": "server.js",
  "dependencies": {
    "express": "^4.18.2",
    "cors": "^2.8.5"
  }
}
ADMIN_PKG_EOF

    # 创建管理面板服务器
    cat > server.js << 'ADMIN_SERVER_EOF'
const express = require('express');
const { exec } = require('child_process');
const fs = require('fs');
const path = require('path');

const app = express();
const PORT = 9000;

app.use(express.json());
app.use(express.static('public'));

// 获取应用状态
app.get('/api/apps', (req, res) => {
    exec('app-manager status', (error, stdout, stderr) => {
        if (error) {
            return res.status(500).json({ error: error.message });
        }
        res.json({ output: stdout });
    });
});

// 控制应用
app.post('/api/apps/:action', (req, res) => {
    const { action } = req.params;
    const { app } = req.body;
    
    const validActions = ['start', 'stop', 'restart'];
    if (!validActions.includes(action)) {
        return res.status(400).json({ error: '无效的操作' });
    }
    
    const command = app ? `app-manager ${action} ${app}` : `app-manager ${action}`;
    
    exec(command, (error, stdout, stderr) => {
        if (error) {
            return res.status(500).json({ error: error.message });
        }
        res.json({ output: stdout });
    });
});

// 系统信息
app.get('/api/system', (req, res) => {
    exec('df -h && free -h && uptime', (error, stdout, stderr) => {
        if (error) {
            return res.status(500).json({ error: error.message });
        }
        res.json({ output: stdout });
    });
});

app.listen(PORT, () => {
    console.log(`🎛️  管理面板启动成功: http://localhost:${PORT}`);
});
ADMIN_SERVER_EOF

    # 创建管理面板前端
    cat > public/index.html << 'ADMIN_HTML_EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>多应用管理面板</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: Arial, sans-serif; background: #f5f5f5; }
        .container { max-width: 1200px; margin: 0 auto; padding: 20px; }
        .header { background: #2c3e50; color: white; padding: 20px; border-radius: 8px; margin-bottom: 20px; }
        .card { background: white; padding: 20px; border-radius: 8px; margin-bottom: 20px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .btn { padding: 8px 16px; margin: 5px; border: none; border-radius: 4px; cursor: pointer; }
        .btn-primary { background: #3498db; color: white; }
        .btn-success { background: #27ae60; color: white; }
        .btn-danger { background: #e74c3c; color: white; }
        .btn-warning { background: #f39c12; color: white; }
        .status { font-family: monospace; background: #2c3e50; color: #ecf0f1; padding: 15px; border-radius: 4px; white-space: pre-wrap; }
        .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 20px; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🎛️ 多应用管理面板</h1>
            <p>主机: 111.67.195.31 | 管理所有部署的应用</p>
        </div>

        <div class="grid">
            <div class="card">
                <h3>应用控制</h3>
                <button class="btn btn-success" onclick="controlApps('start')">启动所有</button>
                <button class="btn btn-danger" onclick="controlApps('stop')">停止所有</button>
                <button class="btn btn-warning" onclick="controlApps('restart')">重启所有</button>
                <button class="btn btn-primary" onclick="getStatus()">刷新状态</button>
            </div>

            <div class="card">
                <h3>单个应用控制</h3>
                <select id="appSelect">
                    <option value="party-system">党员管理系统</option>
                    <option value="app2">应用2</option>
                    <option value="app3">应用3</option>
                </select>
                <br><br>
                <button class="btn btn-success" onclick="controlSingleApp('start')">启动</button>
                <button class="btn btn-danger" onclick="controlSingleApp('stop')">停止</button>
                <button class="btn btn-warning" onclick="controlSingleApp('restart')">重启</button>
            </div>
        </div>

        <div class="card">
            <h3>应用状态</h3>
            <div id="appStatus" class="status">点击"刷新状态"查看应用状态</div>
        </div>

        <div class="card">
            <h3>系统信息</h3>
            <button class="btn btn-primary" onclick="getSystemInfo()">获取系统信息</button>
            <div id="systemInfo" class="status"></div>
        </div>

        <div class="card">
            <h3>快速链接</h3>
            <a href="http://111.67.195.31/party/" target="_blank" class="btn btn-primary">党员管理系统</a>
            <a href="http://111.67.195.31/app2/" target="_blank" class="btn btn-primary">应用2</a>
            <a href="http://111.67.195.31/app3/" target="_blank" class="btn btn-primary">应用3</a>
        </div>
    </div>

    <script>
        async function controlApps(action) {
            try {
                const response = await fetch(`/api/apps/${action}`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' }
                });
                const result = await response.json();
                document.getElementById('appStatus').textContent = result.output || result.error;
            } catch (error) {
                document.getElementById('appStatus').textContent = '错误: ' + error.message;
            }
        }

        async function controlSingleApp(action) {
            const app = document.getElementById('appSelect').value;
            try {
                const response = await fetch(`/api/apps/${action}`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ app })
                });
                const result = await response.json();
                document.getElementById('appStatus').textContent = result.output || result.error;
            } catch (error) {
                document.getElementById('appStatus').textContent = '错误: ' + error.message;
            }
        }

        async function getStatus() {
            try {
                const response = await fetch('/api/apps');
                const result = await response.json();
                document.getElementById('appStatus').textContent = result.output || result.error;
            } catch (error) {
                document.getElementById('appStatus').textContent = '错误: ' + error.message;
            }
        }

        async function getSystemInfo() {
            try {
                const response = await fetch('/api/system');
                const result = await response.json();
                document.getElementById('systemInfo').textContent = result.output || result.error;
            } catch (error) {
                document.getElementById('systemInfo').textContent = '错误: ' + error.message;
            }
        }

        // 页面加载时获取状态
        window.onload = () => {
            getStatus();
        };
    </script>
</body>
</html>
ADMIN_HTML_EOF

    echo "✅ 管理面板创建完成"
}

# 7. 创建应用导航主页
create_home_page() {
    echo "📝 创建应用导航主页..."
    
    mkdir -p $BASE_DIR/shared/home
    
    cat > $BASE_DIR/shared/home/index.html << 'HOME_EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>应用导航 - 111.67.195.31</title>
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
        .header p { 
            color: #7f8c8d; 
            font-size: 1.2em; 
        }
        .apps-grid { 
            display: grid; 
            grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); 
            gap: 25px; 
            margin-bottom: 40px;
        }
        .app-card { 
            background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
            padding: 30px; 
            border-radius: 12px; 
            text-align: center; 
            transition: all 0.3s ease;
            border: 1px solid #dee2e6;
            position: relative;
            overflow: hidden;
        }
        .app-card:hover { 
            transform: translateY(-5px); 
            box-shadow: 0 15px 30px rgba(0,0,0,0.15);
            background: linear-gradient(135deg, #ffffff 0%, #f8f9fa 100%);
        }
        .app-card::before {
            content: '';
            position: absolute;
            top: 0;
            left: 0;
            right: 0;
            height: 4px;
            background: linear-gradient(90deg, #667eea, #764ba2);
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
        .admin-section {
            background: linear-gradient(135deg, #2c3e50 0%, #34495e 100%);
            color: white;
            padding: 25px;
            border-radius: 12px;
            text-align: center;
        }
        .admin-section h3 {
            margin-bottom: 15px;
            font-size: 1.4em;
        }
        .admin-link {
            display: inline-block;
            padding: 12px 25px;
            background: rgba(255,255,255,0.2);
            color: white;
            text-decoration: none;
            border-radius: 25px;
            transition: all 0.3s ease;
            border: 1px solid rgba(255,255,255,0.3);
        }
        .admin-link:hover {
            background: rgba(255,255,255,0.3);
            transform: scale(1.05);
        }
        .status-bar {
            background: #f8f9fa;
            padding: 15px;
            border-radius: 8px;
            margin-top: 30px;
            text-align: center;
            border: 1px solid #dee2e6;
        }
        .status-indicator {
            display: inline-block;
            width: 10px;
            height: 10px;
            background: #28a745;
            border-radius: 50%;
            margin-right: 8px;
            animation: pulse 2s infinite;
        }
        @keyframes pulse {
            0% { opacity: 1; }
            50% { opacity: 0.5; }
            100% { opacity: 1; }
        }
        @media (max-width: 768px) {
            .container { margin: 20px; padding: 30px 20px; }
            .header h1 { font-size: 2em; }
            .apps-grid { grid-template-columns: 1fr; }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🏠 应用导航中心</h1>
            <p>主机: 111.67.195.31 | 多应用管理平台</p>
        </div>

        <div class="apps-grid">
            <div class="app-card">
                <span class="app-icon">🏛️</span>
                <h3>党员管理系统</h3>
                <p>多用户协作的党员信息管理平台，支持数据上传、统计分析和导出功能</p>
                <a href="/party/" class="app-link">进入系统</a>
            </div>

            <div class="app-card">
                <span class="app-icon">📱</span>
                <h3>应用2</h3>
                <p>预留应用位置，可以部署任何Web应用，如博客、API服务等</p>
                <a href="/app2/" class="app-link">访问应用</a>
            </div>

            <div class="app-card">
                <span class="app-icon">🚀</span>
                <h3>应用3</h3>
                <p>预留应用位置，支持快速部署和自定义配置</p>
                <a href="/app3/" class="app-link">访问应用</a>
            </div>

            <div class="app-card">
                <span class="app-icon">📊</span>
                <h3>共享资源</h3>
                <p>共享文件、图片、文档等静态资源访问</p>
                <a href="/shared/" class="app-link">浏览资源</a>
            </div>
        </div>

        <div class="admin-section">
            <h3>🎛️ 系统管理</h3>
            <p>管理所有应用的启动、停止、监控和配置</p>
            <a href="/admin/" class="admin-link">进入管理面板</a>
        </div>

        <div class="status-bar">
            <span class="status-indicator"></span>
            <span>系统运行正常 | 最后更新: <span id="updateTime"></span></span>
        </div>
    </div>

    <script>
        // 更新时间显示
        function updateTime() {
            const now = new Date();
            document.getElementById('updateTime').textContent = now.toLocaleString('zh-CN');
        }
        
        updateTime();
        setInterval(updateTime, 1000);

        // 检查应用状态
        async function checkAppStatus() {
            try {
                const apps = ['/party/', '/app2/', '/app3/', '/admin/'];
                const cards = document.querySelectorAll('.app-card');
                
                for (let i = 0; i < apps.length - 1; i++) {
                    try {
                        const response = await fetch(apps[i] + 'api/health', { 
                            method: 'GET',
                            timeout: 3000 
                        });
                        if (response.ok) {
                            cards[i].style.borderLeft = '4px solid #28a745';
                        } else {
                            cards[i].style.borderLeft = '4px solid #ffc107';
                        }
                    } catch {
                        cards[i].style.borderLeft = '4px solid #dc3545';
                    }
                }
            } catch (error) {
                console.log('状态检查失败:', error);
            }
        }

        // 页面加载完成后检查状态
        window.addEventListener('load', () => {
            setTimeout(checkAppStatus, 1000);
        });
    </script>
</body>
</html>
HOME_EOF

    echo "✅ 应用导航主页创建完成"
}

# 执行所有设置
main() {
    setup_directory_structure
    setup_nginx_proxy
    create_app_manager
    create_app_template
    create_quick_deploy
    create_admin_panel
    create_home_page
    
    # 设置权限
    chown -R root:root $BASE_DIR
    chmod -R 755 $BASE_DIR
    
    echo ""
    echo "🎉 多应用架构设置完成！"
    echo "================================"
    echo "📍 主机地址: http://$HOST_IP"
    echo "📁 应用目录: $BASE_DIR"
    echo ""
    echo "🌐 访问地址:"
    echo "  应用导航: http://$HOST_IP/ (自动跳转到 /home/)"
    echo "  党员管理系统: http://$HOST_IP/party/"
    echo "  应用2: http://$HOST_IP/app2/"
    echo "  应用3: http://$HOST_IP/app3/"
    echo "  管理面板: http://$HOST_IP/admin/"
    echo ""
    echo "🔧 管理命令:"
    echo "  应用管理: app-manager {start|stop|restart|status|list}"
    echo "  快速部署: quick-deploy <app_name> [port]"
    echo "  查看状态: app-manager status"
    echo ""
    echo "📋 下一步:"
    echo "  1. 先解决网络问题: ./offline-fix.sh"
    echo "  2. 测试Nginx配置: nginx -t"
    echo "  3. 重启Nginx: systemctl restart nginx"
    echo "  4. 启动应用: app-manager start"
    echo ""
    echo "✅ 多应用环境已就绪！"
}

# 运行主函数
main