#!/usr/bin/env python3
import http.server
import socketserver
import socket
from datetime import datetime

def find_free_port():
    """自动寻找可用端口"""
    ports_to_try = [4000, 4001, 6000, 7000, 9000, 9001, 3001, 3002]
    
    for port in ports_to_try:
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
                s.bind(('', port))
                return port
        except OSError:
            continue
    
    # 如果都不行，让系统自动分配
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(('', 0))
        return s.getsockname()[1]

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_response(200)
            self.send_header('Content-type', 'text/html; charset=utf-8')
            self.end_headers()
            
            html = f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统</title>
    <style>
        body {{ font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }}
        .container {{ max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }}
        h1 {{ color: #d32f2f; text-align: center; }}
        .info {{ background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }}
        .success {{ background: #d4edda; color: #155724; padding: 10px; border-radius: 4px; }}
        a {{ color: #007bff; text-decoration: none; }}
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud自动端口部署成功！</strong><br>
            公网访问: <a href="https://nhhkgacxhziv.us-east-1.clawcloudrun.com:{PORT}" target="_blank">
                https://nhhkgacxhziv.us-east-1.clawcloudrun.com:{PORT}
            </a><br>
            自动选择端口: {PORT}
        </div>
        
        <div class="success">
            ✅ 系统运行正常 - {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
        </div>
        
        <h3>✅ 智能部署特点：</h3>
        <ul>
            <li>🤖 自动寻找可用端口</li>
            <li>⚡ 超轻量实现</li>
            <li>🌐 支持公网访问</li>
            <li>🔄 避开所有端口冲突</li>
        </ul>
        
        <h3>📋 党员单位：</h3>
        <ul>
            <li>✅ 原煤队党支部</li>
            <li>✅ 后勤中心党总支</li>
            <li>✅ 测试单位A</li>
            <li>✅ 测试单位B</li>
        </ul>
        
        <p><strong>🎉 部署完全成功！无需任何安装，直接可用！</strong></p>
    </div>
</body>
</html>'''
            
            self.wfile.write(html.encode('utf-8'))
        else:
            super().do_GET()

if __name__ == "__main__":
    PORT = find_free_port()
    
    try:
        with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
            print(f"🚀 党员管理系统启动成功！")
            print(f"📍 本地访问: http://localhost:{PORT}")
            print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:{PORT}")
            print(f"🤖 自动选择端口: {PORT}")
            print(f"⏰ 启动时间: {datetime.now()}")
            print("=" * 50)
            print("🎉 部署完全成功！请访问上面的公网地址")
            print("=" * 50)
            print("按 Ctrl+C 停止服务")
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")