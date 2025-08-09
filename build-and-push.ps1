# ClawCloud Base Image 构建和推送脚本

param(
    [string]$Version = "latest",
    [switch]$Push = $false,
    [switch]$Test = $false
)

$ImageName = "clawcloud-base"
$Registry = "ghcr.io/sheldore"

Write-Host "🚀 开始构建 ClawCloud Base Image..." -ForegroundColor Green

# 构建镜像
Write-Host "📦 构建镜像: $ImageName:$Version" -ForegroundColor Yellow
docker build -f Dockerfile.minimal -t "$ImageName:$Version" .

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ 构建失败!" -ForegroundColor Red
    exit 1
}

# 标记镜像
Write-Host "🏷️ 标记镜像..." -ForegroundColor Yellow
docker tag "$ImageName:$Version" "$Registry/$ImageName:$Version"

if ($Version -ne "latest") {
    docker tag "$ImageName:$Version" "$Registry/$ImageName:latest"
}

# 测试镜像
if ($Test) {
    Write-Host "🧪 测试镜像..." -ForegroundColor Yellow
    
    # 停止并删除现有测试容器
    docker stop clawcloud-test 2>$null
    docker rm clawcloud-test 2>$null
    
    # 启动测试容器
    docker run -d --name clawcloud-test -p 80:80 -p 5000:5000 -p 8888:8888 -p 2222:22 "$ImageName:$Version"
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ 测试容器启动成功!" -ForegroundColor Green
        Write-Host "📋 查看日志: docker logs clawcloud-test" -ForegroundColor Cyan
        Write-Host "🌐 访问地址:" -ForegroundColor Cyan
        Write-Host "   - 主页: http://localhost" -ForegroundColor Cyan
        Write-Host "   - 文件管理: http://localhost:5000" -ForegroundColor Cyan
        Write-Host "   - WebSSH: http://localhost:8888" -ForegroundColor Cyan
    } else {
        Write-Host "❌ 测试容器启动失败!" -ForegroundColor Red
    }
}

# 推送镜像
if ($Push) {
    Write-Host "📤 推送镜像到仓库..." -ForegroundColor Yellow
    
    docker push "$Registry/$ImageName:$Version"
    
    if ($Version -ne "latest") {
        docker push "$Registry/$ImageName:latest"
    }
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ 推送成功!" -ForegroundColor Green
        Write-Host "🎉 镜像已发布: $Registry/$ImageName:$Version" -ForegroundColor Green
    } else {
        Write-Host "❌ 推送失败!" -ForegroundColor Red
        exit 1
    }
}

Write-Host "🎉 构建完成!" -ForegroundColor Green
Write-Host "📋 使用方法:" -ForegroundColor Cyan
Write-Host "   docker run -d --name clawcloud -p 80:80 -p 5000:5000 -p 8888:8888 -p 2222:22 $Registry/$ImageName:$Version" -ForegroundColor Cyan