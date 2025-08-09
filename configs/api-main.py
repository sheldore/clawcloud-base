from fastapi import FastAPI
from fastapi.responses import HTMLResponse
import datetime
import os

app = FastAPI(title="ClawCloud API Demo", version="1.0.0")

@app.get("/", response_class=HTMLResponse)
async def root():
    return """
    <!DOCTYPE html>
    <html>
    <head>
        <title>ClawCloud API Demo</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
            .container { max-width: 800px; margin: 0 auto; background: white; padding: 30px; border-radius: 10px; }
            .endpoint { background: #f8f9fa; padding: 15px; margin: 10px 0; border-radius: 5px; }
            .method { display: inline-block; padding: 5px 10px; border-radius: 3px; color: white; font-weight: bold; }
            .get { background: #28a745; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>🚀 ClawCloud FastAPI Demo</h1>
            <p>这是一个运行在 ClawCloud 上的 FastAPI 应用示例</p>
            
            <h3>可用的 API 端点</h3>
            <div class="endpoint">
                <span class="method get">GET</span>
                <strong>/info</strong> - 获取系统信息
            </div>
            <div class="endpoint">
                <span class="method get">GET</span>
                <strong>/time</strong> - 获取当前时间
            </div>
            <div class="endpoint">
                <span class="method get">GET</span>
                <strong>/docs</strong> - API 文档 (Swagger UI)
            </div>
            
            <p><a href="/docs" style="color: #007bff;">点击查看完整 API 文档</a></p>
        </div>
    </body>
    </html>
    """

@app.get("/info")
async def get_info():
    return {
        "app": "ClawCloud API Demo",
        "version": "1.0.0",
        "python_version": os.sys.version.split()[0],
        "environment": "ClawCloud Base Image"
    }

@app.get("/time")
async def get_time():
    return {
        "current_time": datetime.datetime.now().isoformat(),
        "timezone": "UTC",
        "timestamp": datetime.datetime.now().timestamp()
    }

@app.get("/health")
async def health_check():
    return {"status": "healthy", "timestamp": datetime.datetime.now().isoformat()}