#!/usr/bin/env python3
# 超快速部署 - 直接在8888端口上添加党员系统路径

import http.server
import socketserver
import json
from datetime import datetime
import urllib.parse

PORT = 8080  # 使用8080作为备用端口

class QuickPartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/party' or self.path == '/party/':
            self.send_party_page()
        elif self.path == '/party/api/health':
            self.send_json({'status': 'ok', 'message': '党员系统运行正常'})
        elif self.path == '/party/api/units':
            units = [
                {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
                {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
                {'name': '测试单位A', 'fullName': '测试单位A'},
                {'name': '测试单位B', 'fullName': '测试单位B'}
            ]
            self.send_json({'success': True, 'data': units})
        else:
            # 默认页面显示可用服务
            self.send_index()
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_index(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>ClawCloud服务导航</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 600px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #333; text-align: center; }
        .service { background: #e3f2fd; padding: 15px; margin: 10px 0; border-radius: 5px; }
        a { color: #1976d2; text-decoration: none; font-weight: bold; }
        .quick { background: #c8e6c9; padding: 10px; border-radius: 4px; margin: 10px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🌐 ClawCloud服务导航</h1>
        
        <div class="service">
            <h3>🏛️ 党员管理系统</h3>
            <p><a href="/party">点击进入党员管理系统</a></p>
            <small>快速部署，无需等待</small>
        </div>
        
        <div class="quick">
            ⚡ 超快速访问：直接在URL后加 <code>/party</code>
        </div>
    </div>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))
    
    def send_party_page(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .info { background: #fff3cd; color: #856404; padding: 15px; border-radius: 4px; margin: 20px 0; }
        select { width: 100%; padding: 8px; margin: 5px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        
        <div class="info">
            <strong>⚡ 超快速部署成功！</strong><br>
            无需等待端口映射，直接可用<br>
            访问路径: /party
        </div>

        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>

        <div class="section">
            <h3>党员单位</h3>
            <select id="unitSelect">
                <option value="">请选择单位</option>
            </select>
            <button onclick="loadUnits()">加载单位</button>
        </div>

        <div class="section">
            <h3>✅ 快速部署特点</h3>
            <ul>
                <li>⚡ 秒级启动，无需等待</li>
                <li>🚀 使用备用端口8080</li>
                <li>🌐 立即可访问</li>
                <li>📱 响应式设计</li>
            </ul>
        </div>
    </div>

    <script>
        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            
            try {
                const response = await fetch('/party/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message} - ${new Date().toLocaleString()}`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = '❌ 检查失败';
                status.className = 'status error';
            }
        }

        async function loadUnits() {
            try {
                const response = await fetch('/party/api/units');
                const result = await response.json();
                
                if (result.success) {
                    const select = document.getElementById('unitSelect');
                    select.innerHTML = '<option value="">请选择单位</option>';
                    
                    result.data.forEach(unit => {
                        const option = document.createElement('option');
                        option.value = unit.name;
                        option.textContent = unit.fullName;
                        select.appendChild(option);
                    });
                }
            } catch (error) {
                console.error('加载失败:', error);
            }
        }

        // 页面加载时自动执行
        window.onload = function() {
            checkHealth();
            loadUnits();
        };
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

if __name__ == "__main__":
    try:
        with socketserver.TCPServer(("", PORT), QuickPartyHandler) as httpd:
            print(f"⚡ 超快速党员管理系统启动！")
            print(f"📍 本地访问: http://localhost:{PORT}/party")
            print(f"🌐 如果8080端口开放，公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:8080/party")
            print(f"⏰ 启动时间: {datetime.now()}")
            print("=" * 50)
            print("🎉 无需等待，立即可用！")
            print("=" * 50)
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")
        print("💡 尝试其他端口...")
        
        # 尝试其他端口
        for port in [8081, 8082, 9000]:
            try:
                with socketserver.TCPServer(("", port), QuickPartyHandler) as httpd:
                    print(f"⚡ 使用端口{port}启动成功！")
                    print(f"📍 访问: http://localhost:{port}/party")
                    httpd.serve_forever()
                    break
            except:
                continue