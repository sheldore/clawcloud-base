// 多用户版本的前端代码
// 将原有的IndexedDB操作替换为服务器API调用

class PartyDataManager {
    constructor() {
        this.currentUnit = '';
        this.localData = null;
        this.nationalData = null;
        this.detailData = {};
        this.compareResults = null;
        this.isAdmin = false;
        this.adminToken = null;
        this.sessionStateRestored = false;
        this.adminPassword = 'admin123';
        
        // API基础URL - 部署时需要修改为实际服务器地址
        this.apiBaseUrl = window.location.origin.includes('localhost') 
            ? 'http://localhost:3000/api' 
            : '/api';

        // 设置全局引用以便HTML中调用
        window.partyDataManager = this;

        this.init();
    }

    async init() {
        this.bindEvents();
        await this.loadUnitsFromServer();
        this.restoreSessionState();
        this.clearUploadSessionState();
        
        // 检查管理员权限并设置按钮可见性
        setTimeout(() => {
            this.checkAdminPermission();
            this.updateButtonVisibility();
        }, 100);
    }

    // API调用封装
    async apiCall(endpoint, options = {}) {
        const url = `${this.apiBaseUrl}${endpoint}`;
        const defaultOptions = {
            headers: {
                'Content-Type': 'application/json',
                ...(this.adminToken && { 'Authorization': this.adminToken })
            }
        };

        const finalOptions = {
            ...defaultOptions,
            ...options,
            headers: {
                ...defaultOptions.headers,
                ...options.headers
            }
        };

        try {
            const response = await fetch(url, finalOptions);
            const data = await response.json();
            
            if (!response.ok) {
                throw new Error(data.message || `HTTP ${response.status}`);
            }
            
            return data;
        } catch (error) {
            console.error(`API调用失败 ${endpoint}:`, error);
            throw error;
        }
    }

    // 密码验证和权限控制
    async promptAdminPassword() {
        const password = prompt('请输入管理员密码：');
        if (!password) return false;

        try {
            const result = await this.apiCall('/auth/admin', {
                method: 'POST',
                body: JSON.stringify({ password })
            });

            if (result.success) {
                this.isAdmin = true;
                this.adminToken = result.token;
                sessionStorage.setItem('adminAuth', 'true');
                sessionStorage.setItem('adminToken', result.token);
                
                // 刷新统计显示以显示管理员按钮
                await this.updateStatistics();
                alert('管理员权限验证成功！');
                return true;
            }
        } catch (error) {
            alert('密码错误或服务器连接失败！');
        }
        
        return false;
    }

    // 检查管理员权限
    checkAdminPermission() {
        const savedAuth = sessionStorage.getItem('adminAuth');
        const savedToken = sessionStorage.getItem('adminToken');
        
        if (savedAuth === 'true' && savedToken) {
            this.isAdmin = true;
            this.adminToken = savedToken;
            return true;
        }
        return false;
    }

    // 注销管理员权限
    logoutAdmin() {
        this.isAdmin = false;
        this.adminToken = null;
        sessionStorage.removeItem('adminAuth');
        sessionStorage.removeItem('adminToken');
        this.updateStatistics();
        console.log('管理员权限已注销');
    }

    // 从服务器加载单位列表
    async loadUnitsFromServer() {
        try {
            const result = await this.apiCall('/units');
            if (result.success && result.data.length > 0) {
                this.updateUnitSelect(result.data);
                console.log('✅ 单位列表已从服务器加载:', result.data.length, '个单位');
                
                // 单位选项加载完成后，尝试恢复会话状态
                setTimeout(() => {
                    this.restoreSessionStateAfterUnitsLoaded();
                }, 100);
            } else {
                console.warn('⚠️ 服务器中没有单位数据，尝试初始化默认单位');
                await this.initializeDefaultUnits();
            }
        } catch (error) {
            console.error('❌ 加载单位列表失败:', error);
            // 如果服务器连接失败，尝试初始化默认单位
            await this.initializeDefaultUnits();
        }
    }

    // 初始化默认单位数据
    async initializeDefaultUnits() {
        console.log('🔧 初始化默认单位数据...');
        
        const defaultUnits = [
            { name: '原煤队党支部', fullName: '原煤队党支部' },
            { name: '后勤中心党总支', fullName: '后勤中心党总支' },
            { name: '后勤中心（公寓）', fullName: '后勤中心（公寓）' },
            { name: '后勤中心（基本建设）', fullName: '后勤中心（基本建设）' },
            { name: '测试单位A', fullName: '测试单位A' },
            { name: '测试单位B', fullName: '测试单位B' },
            { name: '测试单位C', fullName: '测试单位C' }
        ];

        try {
            await this.apiCall('/units', {
                method: 'POST',
                body: JSON.stringify({ units: defaultUnits })
            });
            
            console.log('✅ 默认单位数据初始化成功');
            
            // 重新加载单位列表
            await this.loadUnitsFromServer();
        } catch (error) {
            console.error('❌ 初始化默认单位失败:', error);
        }
    }

    // 汇总明细数据（上传到服务器）
    async summarizeDetailData(cleanedData, type, filename) {
        if (!this.currentUnit) {
            throw new Error('请先选择单位');
        }

        try {
            // 创建FormData对象
            const formData = new FormData();
            
            // 将数据转换为Excel文件
            const wb = XLSX.utils.book_new();
            const ws = XLSX.utils.aoa_to_sheet(cleanedData);
            XLSX.utils.book_append_sheet(wb, ws, 'Sheet1');
            
            // 生成Excel文件的二进制数据
            const wbout = XLSX.write(wb, { bookType: 'xlsx', type: 'array' });
            const blob = new Blob([wbout], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' });
            
            formData.append('file', blob, filename);
            formData.append('unit', this.currentUnit);
            formData.append('type', type);

            const response = await fetch(`${this.apiBaseUrl}/data/upload`, {
                method: 'POST',
                body: formData
            });

            const result = await response.json();
            
            if (!response.ok) {
                throw new Error(result.message || '上传失败');
            }

            return { recordCount: result.recordCount };
        } catch (error) {
            console.error('上传数据到服务器失败:', error);
            throw error;
        }
    }

    // 获取所有单位的统计数据
    async getAllUnitsStatistics() {
        try {
            const result = await this.apiCall('/data/summary');
            return result.success ? result.data : {};
        } catch (error) {
            console.error('获取汇总统计失败:', error);
            return {};
        }
    }

    // 获取单位统计信息
    async getUnitStatistics() {
        if (!this.currentUnit) return {};
        
        try {
            const result = await this.apiCall(`/data/unit/${this.currentUnit}`);
            return result.success ? result.data : {};
        } catch (error) {
            console.error('获取单位统计失败:', error);
            return {};
        }
    }

    // 导出数据功能
    async exportData() {
        if (!this.isAdmin) {
            if (!await this.promptAdminPassword()) {
                return;
            }
        }
        
        try {
            console.log('开始导出数据...');
            
            const response = await fetch(`${this.apiBaseUrl}/data/export`, {
                method: 'GET',
                headers: {
                    'Authorization': this.adminToken
                }
            });

            if (!response.ok) {
                const error = await response.json();
                throw new Error(error.message || '导出失败');
            }

            // 下载文件
            const blob = await response.blob();
            const url = window.URL.createObjectURL(blob);
            const a = document.createElement('a');
            a.href = url;
            a.download = `汇总统计_${new Date().toISOString().split('T')[0]}.xlsx`;
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
            window.URL.revokeObjectURL(url);
            
            console.log('✅ 数据导出完成');
        } catch (error) {
            console.error('导出失败:', error);
            alert('导出失败: ' + error.message);
        }
    }

    // 导入汇总数据
    async importSummaryData(file) {
        if (!this.isAdmin) {
            if (!await this.promptAdminPassword()) {
                return;
            }
        }

        try {
            console.log('开始导入汇总数据...');
            
            this.showProgress('正在上传文件...', 20);
            
            const formData = new FormData();
            formData.append('file', file);

            const response = await fetch(`${this.apiBaseUrl}/data/import`, {
                method: 'POST',
                headers: {
                    'Authorization': this.adminToken
                },
                body: formData
            });

            this.showProgress('正在处理数据...', 60);

            const result = await response.json();
            
            if (!response.ok) {
                throw new Error(result.message || '导入失败');
            }
            
            this.showProgress('导入完成', 100);
            this.hideProgress();
            
            // 更新统计显示
            await this.updateStatistics();
            
            alert(`汇总数据导入成功！\n文件：${file.name}\n数据行数：${result.recordCount}`);
            
        } catch (error) {
            this.hideProgress();
            console.error('导入汇总数据失败:', error);
            alert('导入失败: ' + error.message);
        }
    }

    // 清除当前单位数据功能
    async clearCurrentUnitData() {
        if (!this.isAdmin) {
            if (!await this.promptAdminPassword()) {
                return;
            }
        }
        
        if (!this.currentUnit) {
            alert('请先选择单位');
            return;
        }
        
        if (!confirm(`确定要清除单位"${this.currentUnit}"的所有数据吗？\n\n此操作不可恢复！`)) {
            return;
        }
        
        try {
            await this.apiCall(`/data/unit/${this.currentUnit}`, {
                method: 'DELETE',
                headers: {
                    'Authorization': this.adminToken
                }
            });
            
            await this.updateStatistics();
            alert('数据清除成功！');
        } catch (error) {
            console.error('清除数据失败:', error);
            alert('清除数据失败: ' + error.message);
        }
    }

    // 显示导入对话框
    showImportDialog() {
        if (!this.isAdmin) {
            if (!this.promptAdminPassword()) {
                return;
            }
        }

        const fileInput = document.createElement('input');
        fileInput.type = 'file';
        fileInput.accept = '.xlsx,.xls';
        fileInput.style.display = 'none';
        
        fileInput.addEventListener('change', (e) => {
            const file = e.target.files[0];
            if (file) {
                this.importSummaryData(file);
            }
        });
        
        document.body.appendChild(fileInput);
        fileInput.click();
        document.body.removeChild(fileInput);
    }

    // 更新统计信息
    async updateStatistics() {
        const summary = document.getElementById('statsSummary');
        
        if (!summary) {
            console.error('找不到统计显示区域 #statsSummary');
            return;
        }

        try {
            console.log('开始更新统计信息...');
            
            // 获取所有单位的统计数据
            const allUnitsStats = await this.getAllUnitsStatistics();
            const currentUnitStats = this.currentUnit ? await this.getUnitStatistics() : {};

            console.log('📊 统计数据调试:', {
                allUnitsStats,
                currentUnitStats,
                currentUnit: this.currentUnit,
                hasData: Object.keys(allUnitsStats).length > 0,
                allUnitsCount: Object.keys(allUnitsStats).length,
                currentUnitDataKeys: currentUnitStats ? Object.keys(currentUnitStats) : []
            });

            let html = '';

            // 显示数据更新时间和状态
            const hasAnyData = Object.keys(allUnitsStats).length > 0;
            html += `
                <div class="stats-header ${hasAnyData ? 'has-data' : 'no-data'}">
                    <h3>📊 数据统计报告</h3>
                    <p class="update-time">最后更新: ${new Date().toLocaleString()}</p>
                    ${hasAnyData ?
                    '<p class="data-status">✅ 已有数据，统计结果如下</p>' :
                    '<p class="data-status">⚠️ 暂无数据，请上传明细数据后查看统计结果</p>'
                }
                    ${!hasAnyData && this.currentUnit ?
                    `<div class="quick-actions" style="margin-top: 15px;">
                            <button onclick="window.partyDataManager.uploadSampleData()" class="btn btn-primary" style="margin-right: 10px;">上传示例数据</button>
                        </div>` : ''
                }
                </div>
            `;

            // 当前单位统计
            if (this.currentUnit) {
                const hasCurrentUnitData = currentUnitStats && Object.keys(currentUnitStats).length > 0;

                html += `
                    <div class="current-unit-stats">
                        <h4>🏢 ${this.currentUnit} - 当前单位统计</h4>
                        <div class="stats-grid">
                            ${hasCurrentUnitData ? this.generateStatsItems(currentUnitStats) : '<p class="no-data">暂无当前单位数据</p>'}
                        </div>
                    </div>
                `;
            } else {
                html += `
                    <div class="no-unit-selected">
                        <p>⚠️ 请先选择单位查看当前单位统计</p>
                    </div>
                `;
            }

            // 管理员密码验证按钮（当未登录时显示）
            if (!this.isAdmin) {
                html += `
                    <div class="admin-login">
                        <button class="btn btn-primary" onclick="window.partyDataManager.promptAdminPassword()">
                            🔐 输入管理员密码
                        </button>
                        <small class="login-hint">输入密码后可使用导出和清除功能</small>
                    </div>
                `;
            }

            // 管理员操作按钮和汇总统计（登录后显示）
            if (this.isAdmin) {
                html += `
                    <div class="admin-actions">
                        <div class="admin-buttons">
                            <button id="exportBtn" class="btn btn-success" ${hasAnyData ? '' : 'disabled'} onclick="window.partyDataManager.exportData()">
                                📊 导出汇总数据
                            </button>
                            <button id="importBtn" class="btn btn-warning" onclick="window.partyDataManager.showImportDialog()">
                                📥 导入汇总数据
                            </button>
                            <button id="clearBtn" class="btn btn-danger" onclick="window.partyDataManager.clearCurrentUnitData()">
                                🗑️ 清除当前单位数据
                            </button>
                        </div>
                        <div class="admin-hint">
                            <small>💡 管理员功能：导出Excel报表、导入修改后的数据或清除数据</small>
                        </div>
                    </div>
                    
                    <div class="all-units-stats">
                        <h4>📈 所有单位汇总统计</h4>
                        <div class="summary-table">
                            ${this.generateSummaryTable(allUnitsStats)}
                        </div>
                    </div>
                `;
            }

            summary.innerHTML = html;

            console.log('✅ 统计信息更新完成');

        } catch (error) {
            console.error('统计信息加载失败:', error);
            summary.innerHTML = `
                <div class="error-message">
                    <h4>❌ 统计信息加载失败</h4>
                    <p style="color: red;">${error.message}</p>
                    <button onclick="window.partyDataManager.updateStatistics()" class="btn btn-primary">重试</button>
                </div>
            `;
        }
    }

    // 其他现有函数保持不变...
    // (这里包含所有其他现有的函数，如 generateStatsItems, generateSummaryTable, analyzeOrganizationTypes 等)
    
    // 为了简化，这里只列出关键的修改部分
    // 实际使用时需要包含所有原有的辅助函数
}