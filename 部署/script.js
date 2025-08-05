class PartyDataManager {
    constructor() {
        this.currentUnit = '';
        this.localData = null;
        this.nationalData = null;
        this.detailData = {};
        this.compareResults = null;
        this.dbName = 'PartyDataDB';
        this.dbVersion = 1;
        this.db = null;
        this.sessionStateRestored = false; // 会话状态恢复标志
        this.isAdmin = false; // 管理员权限状态
        this.adminPassword = 'admin123'; // 管理员密码

        // 设置全局引用以便HTML中调用
        window.partyDataManager = this;

        this.init();
    }

    async init() {
        await this.initDB();
        this.bindEvents();
        await this.loadUnitsFromDatabaseAndUpdate();
        // restoreSessionState 现在在 loadUnitsFromDatabaseAndUpdate 中调用
        this.clearUploadSessionState(); // 清除第二步和第三步的上传数据
        this.loadStoredData();
    }

    async loadUnitsFromDatabaseAndUpdate() {
        try {
            const units = await this.loadUnitsFromDatabase();
            console.log('📊 从数据库加载的单位数据:', units);

            if (units.length > 0) {
                this.updateUnitSelect(units);
                console.log('✅ 单位列表已加载:', units.length, '个单位');

                // 单位选项加载完成后，尝试恢复会话状态
                // 使用多次重试确保DOM完全更新
                setTimeout(() => {
                    this.restoreSessionStateAfterUnitsLoaded();
                }, 100);

                setTimeout(() => {
                    this.restoreSessionStateAfterUnitsLoaded();
                }, 300);

                setTimeout(() => {
                    this.restoreSessionStateAfterUnitsLoaded();
                }, 500);
            } else {
                console.warn('⚠️ 数据库中没有单位数据，尝试初始化默认单位');
                await this.initializeDefaultUnits();
            }
        } catch (error) {
            console.error('❌ 加载单位列表失败:', error);
            // 如果数据库加载失败，尝试初始化默认单位
            await this.initializeDefaultUnits();
        }
    }

    // 保存会话状态
    saveSessionState() {
        const sessionState = {
            currentUnit: this.currentUnit,
            timestamp: new Date().toISOString()
        };
        sessionStorage.setItem('partyDataManagerState', JSON.stringify(sessionState));
    }

    // 恢复会话状态
    restoreSessionState() {
        try {
            const savedState = sessionStorage.getItem('partyDataManagerState');
            if (savedState) {
                const state = JSON.parse(savedState);
                if (state.currentUnit) {
                    // 延迟恢复，确保DOM和单位选项已加载
                    setTimeout(() => {
                        const unitSelect = document.getElementById('unitSelect');
                        if (unitSelect) {
                            // 检查选项是否存在
                            const option = Array.from(unitSelect.options).find(opt => opt.value === state.currentUnit);
                            if (option) {
                                unitSelect.value = state.currentUnit;
                                this.currentUnit = state.currentUnit;
                                console.log('✅ 恢复单位选择:', state.currentUnit);
                                this.updateUI();
                                // 立即更新统计信息
                                this.updateStatistics();
                            } else {
                                console.warn('⚠️ 保存的单位不存在于当前选项中:', state.currentUnit);
                                // 清除无效的会话状态
                                sessionStorage.removeItem('partyDataManagerState');
                            }
                        }
                    }, 200);
                }
            }
        } catch (error) {
            console.warn('恢复会话状态失败:', error);
        }
    }

    // 在单位选项加载完成后恢复会话状态
    restoreSessionStateAfterUnitsLoaded() {
        // 防止重复执行
        if (this.sessionStateRestored) {
            return;
        }

        try {
            const savedState = sessionStorage.getItem('partyDataManagerState');
            console.log('🔄 尝试恢复会话状态:', savedState);

            if (savedState) {
                const state = JSON.parse(savedState);
                if (state.currentUnit) {
                    const unitSelect = document.getElementById('unitSelect');
                    if (unitSelect && unitSelect.options.length > 1) { // 确保选项已加载
                        console.log('📋 当前单位选项:', Array.from(unitSelect.options).map(opt => opt.value));

                        // 检查选项是否存在
                        const option = Array.from(unitSelect.options).find(opt => opt.value === state.currentUnit);
                        if (option) {
                            unitSelect.value = state.currentUnit;
                            this.currentUnit = state.currentUnit;
                            this.sessionStateRestored = true; // 标记已恢复
                            console.log('✅ 成功恢复单位选择:', state.currentUnit);

                            // 触发change事件以确保UI更新
                            const changeEvent = new Event('change', { bubbles: true });
                            unitSelect.dispatchEvent(changeEvent);

                            // 更新UI和统计信息
                            this.updateUI();
                            this.updateStatistics();
                        } else {
                            console.warn('⚠️ 保存的单位不存在于当前选项中:', state.currentUnit);
                            console.warn('可用选项:', Array.from(unitSelect.options).map(opt => `${opt.value}: ${opt.text}`));
                            // 清除无效的会话状态
                            sessionStorage.removeItem('partyDataManagerState');
                        }
                    } else {
                        console.log('⏳ 单位选项还未完全加载，等待下次重试...');
                    }
                }
            } else {
                console.log('📝 没有保存的会话状态');
            }
        } catch (error) {
            console.error('❌ 恢复会话状态失败:', error);
        }
    }

    // 清除会话状态（用于第二步和第三步数据）
    clearUploadSessionState() {
        // 清除上传相关的临时数据
        this.localData = null;
        this.nationalData = null;
        this.detailData = {};
        this.compareResults = null;

        // 清除界面状态
        document.getElementById('localDataStatus').innerHTML = '';
        document.getElementById('nationalDataStatus').innerHTML = '';
        document.getElementById('compareResult').className = 'result-area';

        document.querySelectorAll('.detail-status').forEach(status => {
            status.innerHTML = '';
        });

        document.querySelectorAll('.detail-file').forEach(input => {
            input.value = '';
        });

        this.updateCompareButton();
    }

    // 初始化IndexedDB
    async initDB() {
        return new Promise((resolve, reject) => {
            const request = indexedDB.open(this.dbName, this.dbVersion);

            request.onerror = () => reject(request.error);
            request.onsuccess = () => {
                this.db = request.result;
                resolve();
            };

            request.onupgradeneeded = (event) => {
                const db = event.target.result;

                // 创建存储对象
                if (!db.objectStoreNames.contains('units')) {
                    const unitStore = db.createObjectStore('units', { keyPath: 'name' });
                }

                if (!db.objectStoreNames.contains('summaryData')) {
                    const summaryStore = db.createObjectStore('summaryData', { keyPath: 'id', autoIncrement: true });
                    summaryStore.createIndex('unit', 'unit', { unique: false });
                    summaryStore.createIndex('type', 'type', { unique: false });
                }
            };
        });
    }

    // 绑定事件
    bindEvents() {
        // 单位选择
        document.getElementById('unitSelect').addEventListener('change', (e) => {
            this.currentUnit = e.target.value;
            this.saveSessionState(); // 保存会话状态
            this.clearUploadSessionState(); // 清除上传数据
            this.updateUI();
            this.loadUnitData();
        });

        // 单位管理
        document.getElementById('manageUnitsBtn').addEventListener('click', () => {
            this.toggleUnitManagementPanel();
        });

        document.getElementById('unitFile').addEventListener('change', (e) => {
            this.handleUnitFileUpload(e.target);
        });

        document.getElementById('downloadUnitTemplate').addEventListener('click', () => {
            this.downloadUnitTemplate();
        });

        document.getElementById('saveUnitsBtn').addEventListener('click', () => {
            this.saveUnitList();
        });

        document.getElementById('cancelUnitsBtn').addEventListener('click', () => {
            this.toggleUnitManagementPanel();
        });

        // 基础数据上传
        this.setupFileUpload('localDataFile', 'localDataStatus', (data) => {
            this.localData = data;
            console.log('单机数据上传成功:', data.length, '行');
            this.updateCompareButton();
        });

        this.setupFileUpload('nationalDataFile', 'nationalDataStatus', (data) => {
            this.nationalData = data;
            console.log('全国数据上传成功:', data.length, '行');
            this.updateCompareButton();
        });

        // 比对按钮
        document.getElementById('compareBtn').addEventListener('click', () => {
            this.compareData();
        });

        // 明细数据上传
        document.querySelectorAll('.detail-file').forEach(input => {
            input.addEventListener('change', (e) => {
                const type = e.target.closest('.detail-item').dataset.type;
                this.handleDetailFileUpload(e.target, type);
            });
        });

        // 导出和清除按钮
        document.getElementById('exportBtn').addEventListener('click', () => {
            this.exportSummaryData();
        });

        document.getElementById('clearBtn').addEventListener('click', () => {
            this.clearUnitData();
        });

        // 拖拽上传
        this.setupDragAndDrop();
    }

    // 设置文件上传
    setupFileUpload(inputId, statusId, callback) {
        const input = document.getElementById(inputId);
        const status = document.getElementById(statusId);

        input.addEventListener('change', async (e) => {
            const file = e.target.files[0];
            if (!file) return;

            // 重置状态
            status.className = 'file-status';
            status.innerHTML = '';

            try {
                // 第一步：读取文件
                this.showProgress('正在读取文件...', 20);
                const data = await this.readExcelFile(file);

                // 第二步：模板比对验证（针对基础数据）
                if (inputId === 'localDataFile' || inputId === 'nationalDataFile') {
                    this.showProgress('正在进行模板比对...', 40);
                    const templateType = inputId === 'localDataFile' ? 'local' : 'national';
                    await this.validateBaseTemplate(data, templateType);

                    this.showProgress('模板验证通过', 80);
                } else {
                    // 第三步明细数据的验证
                    this.showProgress('正在验证文件格式...', 60);
                    const validationResult = this.validateFileStructure(data, inputId);

                    if (!validationResult.isValid) {
                        throw new Error(validationResult.issues.join('\n'));
                    }
                }

                this.showProgress('文件处理完成', 100);
                this.hideProgress();

                status.className = 'file-status success';
                status.innerHTML = `
                    <div class="status-success">
                        <strong>✓ ${file.name} 上传成功</strong>
                        <div class="file-details">
                            <span>数据行数: ${data.length - 1} 行</span>
                            <span>表头字段: ${data[0].length} 个</span>
                        </div>
                        ${inputId === 'localDataFile' || inputId === 'nationalDataFile' ?
                        '<div class="template-validation"><small>✓ 模板格式验证通过</small></div>' : ''
                    }
                    </div>
                `;
                callback(data);

            } catch (error) {
                this.hideProgress();
                status.className = 'file-status error';
                status.innerHTML = `
                    <div class="status-error">
                        <strong>✗ ${file.name} 处理失败</strong>
                        <div class="error-details">
                            <div class="error-message">${error.message}</div>
                            <div class="error-suggestions">
                                ${this.getErrorSuggestions(error.message)}
                            </div>
                        </div>
                    </div>
                `;
            }
        });
    }

    // 设置拖拽上传
    setupDragAndDrop() {
        const uploadAreas = document.querySelectorAll('.upload-area');

        uploadAreas.forEach(area => {
            area.addEventListener('dragover', (e) => {
                e.preventDefault();
                area.classList.add('dragover');
            });

            area.addEventListener('dragleave', () => {
                area.classList.remove('dragover');
            });

            area.addEventListener('drop', (e) => {
                e.preventDefault();
                area.classList.remove('dragover');

                const files = e.dataTransfer.files;
                if (files.length > 0) {
                    const input = area.parentElement.querySelector('input[type="file"]');
                    input.files = files;
                    input.dispatchEvent(new Event('change'));
                }
            });
        });
    }

    // 读取Excel文件
    async readExcelFile(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();

            reader.onload = (e) => {
                try {
                    const data = new Uint8Array(e.target.result);
                    const workbook = XLSX.read(data, { type: 'array' });
                    const firstSheet = workbook.Sheets[workbook.SheetNames[0]];
                    const jsonData = XLSX.utils.sheet_to_json(firstSheet, { header: 1 });

                    // 过滤空行
                    const filteredData = jsonData.filter(row =>
                        row.some(cell => cell !== null && cell !== undefined && cell !== '')
                    );

                    resolve(filteredData);
                } catch (error) {
                    reject(new Error('Excel文件格式错误'));
                }
            };

            reader.onerror = () => reject(new Error('文件读取失败'));
            reader.readAsArrayBuffer(file);
        });
    }

    // 验证文件结构
    validateFileStructure(data, inputId) {
        const result = {
            isValid: true,
            issues: []
        };

        // 基本结构检查
        if (!data || data.length < 2) {
            result.isValid = false;
            result.issues.push('文件为空或数据不足（至少需要表头和一行数据）');
            return result;
        }

        const headers = data[0];
        const dataType = inputId === 'localDataFile' ? 'local' : 'national';

        console.log(`验证${dataType}文件，表头:`, headers);

        // 检查表头是否存在
        if (!headers || headers.length === 0) {
            result.isValid = false;
            result.issues.push('未找到表头行');
            return result;
        }

        // 检查必要字段
        const requiredFields = this.getRequiredFieldsForValidation(dataType);
        const missingFields = [];
        const foundFields = [];

        requiredFields.forEach(fieldGroup => {
            const fieldFound = fieldGroup.keywords.some(keyword => {
                return headers.some(header => {
                    const headerStr = (header || '').toString().trim();
                    return headerStr.includes(keyword);
                });
            });

            if (fieldFound) {
                foundFields.push(fieldGroup.name);
            } else {
                missingFields.push({
                    name: fieldGroup.name,
                    keywords: fieldGroup.keywords,
                    required: fieldGroup.required
                });
            }
        });

        // 处理缺失字段
        missingFields.forEach(field => {
            if (field.required) {
                result.isValid = false;
                result.issues.push(`缺少必要字段"${field.name}"，请确保表格包含以下列名之一: ${field.keywords.join('、')}`);
            } else {
                result.issues.push(`建议添加"${field.name}"字段，可使用列名: ${field.keywords.join('、')}`);
            }
        });

        // 检查数据行
        const dataRows = data.slice(1);
        if (dataRows.length === 0) {
            result.issues.push('文件只有表头，没有数据行');
        }

        // 检查身份证号格式（抽样检查前5行）
        const idCardIndex = this.findColumnIndex(headers, ['身份证', '身份证号', '身份证号码']);
        if (idCardIndex !== -1) {
            const invalidIdCards = [];
            for (let i = 1; i <= Math.min(6, data.length - 1); i++) {
                const idCard = data[i][idCardIndex];
                if (idCard && !this.isValidIdCardFormat(idCard)) {
                    invalidIdCards.push(`第${i}行: ${idCard}`);
                }
            }
            if (invalidIdCards.length > 0) {
                result.issues.push(`身份证号格式可能有误: ${invalidIdCards.join(', ')}`);
            }
        }

        // 检查日期格式
        const dateIssues = this.validateDateFormatsDetailed(data, headers);
        if (dateIssues.length > 0) {
            result.issues.push(...dateIssues);
        }

        console.log(`${dataType}文件验证结果:`, result);
        return result;
    }

    // 获取验证所需字段
    getRequiredFieldsForValidation(type) {
        const commonFields = [
            { name: '姓名', keywords: ['姓名'], required: true },
            { name: '性别', keywords: ['性别'], required: false },
            { name: '民族', keywords: ['民族'], required: false },
            { name: '学历', keywords: ['学历'], required: false }
        ];

        if (type === 'local') {
            return [
                ...commonFields,
                { name: '身份证号', keywords: ['身份证号', '身份证'], required: true },
                { name: '入党时间', keywords: ['入党时间', '入党日期'], required: false },
                { name: '个人身份', keywords: ['个人身份', '工作岗位', '岗位'], required: false }
            ];
        } else {
            return [
                ...commonFields,
                { name: '身份证号码', keywords: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '入党日期', keywords: ['入党日期', '入党时间'], required: false },
                { name: '工作岗位', keywords: ['工作岗位', '个人身份', '岗位'], required: false }
            ];
        }
    }

    // 验证身份证号格式
    isValidIdCardFormat(idCard) {
        if (!idCard) return false;
        const idStr = idCard.toString().trim();
        // 18位身份证号格式检查
        return /^[1-9]\d{5}(19|20)\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])\d{3}[\dXx]$/.test(idStr);
    }

    // 详细的日期格式验证
    validateDateFormatsDetailed(data, headers) {
        const issues = [];
        const dateColumns = [];

        // 查找日期列
        headers.forEach((header, index) => {
            const headerStr = (header || '').toString();
            if (headerStr.includes('时间') || headerStr.includes('日期') ||
                headerStr.includes('出生') || headerStr.includes('入党')) {
                dateColumns.push({ index, name: headerStr });
            }
        });

        // 检查日期格式（前5行）
        dateColumns.forEach(col => {
            const invalidDates = [];
            for (let i = 1; i <= Math.min(6, data.length - 1); i++) {
                const cellValue = data[i][col.index];
                if (cellValue && !this.isValidDate(cellValue)) {
                    invalidDates.push(`第${i}行`);
                }
            }
            if (invalidDates.length > 0) {
                issues.push(`"${col.name}"列日期格式可能有误: ${invalidDates.join(', ')}`);
            }
        });

        return issues;
    }

    // 验证明细数据模板（基于实际模板文件）
    async validateDetailTemplate(data, type) {
        const result = {
            isValid: true,
            issues: [],
            warnings: []
        };

        // 基本结构检查
        if (!data || data.length < 2) {
            result.isValid = false;
            result.issues.push('文件为空或数据不足');
            return result;
        }

        try {
            // 获取实际模板的字段定义
            const actualTemplate = await this.getActualTemplateFields(type);
            const templateFields = actualTemplate.fields;
            const expectedHeaders = actualTemplate.originalHeaders;

            // 处理可能的表头位置（有些模板表头不在第一行）
            let headers = data[0];
            let dataStartRow = 1;

            // 检查是否需要跳过标题行
            if (this.isHeaderRow(data[0]) === false && data.length > 1) {
                headers = data[1];
                dataStartRow = 2;
            }

            if (!headers || headers.length === 0) {
                result.isValid = false;
                result.issues.push('未找到表头行');
                return result;
            }

            // 严格检查字段顺序和内容
            const orderAndContentIssues = this.checkStrictFieldOrder(headers, expectedHeaders, type);
            if (orderAndContentIssues.length > 0) {
                result.isValid = false;
                result.issues.push(...orderAndContentIssues);
            }

            // 检查必要字段（只有在字段顺序正确的情况下才检查）
            if (result.isValid) {
                const missingRequired = [];

                templateFields.forEach(field => {
                    if (field.required) {
                        const fieldFound = headers.some(header => {
                            const headerStr = (header || '').toString().trim();
                            return headerStr === field.originalHeader;
                        });

                        if (!fieldFound) {
                            missingRequired.push(field);
                        }
                    }
                });

                if (missingRequired.length > 0) {
                    result.isValid = false;
                    missingRequired.forEach(field => {
                        result.issues.push(`缺少必要字段"${field.originalHeader}"`);
                    });
                }
            }

            // 检查身份证号格式（如果存在）
            const idCardIssues = this.validateDetailIdCards(data, headers, dataStartRow);
            if (idCardIssues.length > 0) {
                result.warnings.push(...idCardIssues);
            }

            // 检查日期格式
            const dateIssues = this.validateDetailDateFormats(data, headers, templateFields, dataStartRow);
            if (dateIssues.length > 0) {
                result.warnings.push(...dateIssues);
            }

        } catch (error) {
            result.isValid = false;
            result.issues.push(`模板验证失败: ${error.message}`);
        }

        return result;
    }

    // 判断是否为表头行
    isHeaderRow(row) {
        if (!row) return false;
        const rowStr = row.join('').toString();
        return rowStr.includes('姓名') || rowStr.includes('序号') || rowStr.includes('党组织');
    }

    // 严格检查字段顺序（与实际模板文件完全一致）
    checkStrictFieldOrder(userHeaders, expectedHeaders, type) {
        const issues = [];

        // 清理表头数据
        const cleanUserHeaders = userHeaders.map(h => (h || '').toString().trim()).filter(h => h !== '');
        const cleanExpectedHeaders = expectedHeaders.map(h => (h || '').toString().trim()).filter(h => h !== '');

        // 检查字段数量
        if (cleanUserHeaders.length !== cleanExpectedHeaders.length) {
            issues.push(`字段数量不匹配：用户文件有${cleanUserHeaders.length}个字段，模板要求${cleanExpectedHeaders.length}个字段`);
        }

        // 逐个检查字段名称和顺序
        const maxLength = Math.max(cleanUserHeaders.length, cleanExpectedHeaders.length);
        for (let i = 0; i < maxLength; i++) {
            const userHeader = cleanUserHeaders[i] || '';
            const expectedHeader = cleanExpectedHeaders[i] || '';

            if (userHeader !== expectedHeader) {
                if (i < cleanUserHeaders.length && i < cleanExpectedHeaders.length) {
                    issues.push(`第${i + 1}个字段不匹配：用户文件为"${userHeader}"，模板要求"${expectedHeader}"`);
                } else if (i >= cleanUserHeaders.length) {
                    issues.push(`缺少第${i + 1}个字段："${expectedHeader}"`);
                } else {
                    issues.push(`多余的第${i + 1}个字段："${userHeader}"`);
                }
            }
        }

        // 如果有错误，提供完整的期望格式
        if (issues.length > 0) {
            issues.push(`\n模板文件路径：表格/${type}${this.getTypeLabel(type)}.xlsx`);
            issues.push(`期望的完整字段顺序：\n${cleanExpectedHeaders.map((h, i) => `${i + 1}. ${h}`).join('\n')}`);
            issues.push(`\n请确保您的Excel文件字段顺序与模板文件完全一致！`);
        }

        return issues;
    }

    // 检查字段顺序
    checkFieldOrder(headers, templateFields) {
        const issues = [];
        const expectedOrder = templateFields.map(field => field.name);
        const actualOrder = [];

        // 找出实际存在的字段及其位置
        templateFields.forEach(field => {
            const foundIndex = headers.findIndex(header => {
                const headerStr = (header || '').toString().trim();
                return field.possibleNames.some(name =>
                    headerStr === name || headerStr.includes(name)
                );
            });

            if (foundIndex !== -1) {
                actualOrder.push({
                    name: field.name,
                    actualIndex: foundIndex,
                    expectedIndex: templateFields.indexOf(field),
                    actualHeader: headers[foundIndex]
                });
            }
        });

        // 检查顺序是否正确
        for (let i = 0; i < actualOrder.length - 1; i++) {
            const current = actualOrder[i];
            const next = actualOrder[i + 1];

            if (current.actualIndex > next.actualIndex && current.expectedIndex < next.expectedIndex) {
                issues.push(`字段顺序错误："${current.actualHeader}"应该在"${next.actualHeader}"之前`);
            }
        }

        // 生成期望的字段顺序提示
        if (issues.length > 0) {
            const expectedHeaders = templateFields
                .filter(field => actualOrder.some(ao => ao.name === field.name))
                .map(field => {
                    const actualField = actualOrder.find(ao => ao.name === field.name);
                    return actualField ? actualField.actualHeader : field.possibleNames[0];
                });

            issues.push(`期望的字段顺序：${expectedHeaders.join(' → ')}`);
        }

        return issues;
    }

    // 读取表格文件夹中的实际模板文件
    async loadActualTemplate(type) {
        const templateFiles = {
            '1': '表格/1党员花名册.xlsx',
            '2': '表格/2党组织名单.xls',
            '4': '表格/4入党申请人名册.xlsx',
            '5': '表格/5发展党员名册.xlsx',
            '6': '表格/6转入党员名册.xls',
            '7': '表格/7转出党员名册.xls',
            '10': '表格/10死亡党员名册.xls'
        };

        const templateFile = templateFiles[type];
        if (!templateFile) {
            throw new Error(`未找到类型${type}的模板文件`);
        }

        try {
            // 使用fetch读取模板文件
            const response = await fetch(templateFile);
            if (!response.ok) {
                throw new Error(`无法读取模板文件: ${templateFile}`);
            }

            const arrayBuffer = await response.arrayBuffer();
            const data = new Uint8Array(arrayBuffer);
            const workbook = XLSX.read(data, { type: 'array' });
            const firstSheet = workbook.Sheets[workbook.SheetNames[0]];
            const jsonData = XLSX.utils.sheet_to_json(firstSheet, { header: 1 });

            // 过滤空行
            const filteredData = jsonData.filter(row =>
                row.some(cell => cell !== null && cell !== undefined && cell !== '')
            );

            return filteredData;
        } catch (error) {
            console.error(`读取模板文件失败: ${templateFile}`, error);
            // 如果无法读取实际模板文件，返回预定义的模板
            return this.getFallbackTemplate(type);
        }
    }

    // 从实际模板数据中提取字段定义
    async getActualTemplateFields(type) {
        try {
            const templateData = await this.loadActualTemplate(type);

            if (!templateData || templateData.length === 0) {
                throw new Error('模板文件为空');
            }

            // 找到表头行
            let headerRow = null;
            let headerRowIndex = 0;

            // 检查前几行，找到包含"姓名"或其他关键字段的行
            for (let i = 0; i < Math.min(3, templateData.length); i++) {
                const row = templateData[i];
                const rowStr = row.join('').toString();
                if (rowStr.includes('姓名') || rowStr.includes('党组织') || rowStr.includes('序号')) {
                    headerRow = row;
                    headerRowIndex = i;
                    break;
                }
            }

            if (!headerRow) {
                throw new Error('未找到有效的表头行');
            }

            // 将表头转换为字段定义
            const fields = headerRow.map((header, index) => {
                const headerStr = (header || '').toString().trim();
                if (!headerStr) return null;

                return {
                    name: headerStr,
                    possibleNames: [headerStr],
                    required: this.isRequiredField(headerStr),
                    index: index,
                    originalHeader: headerStr
                };
            }).filter(field => field !== null);

            return {
                fields: fields,
                headerRowIndex: headerRowIndex,
                originalHeaders: headerRow
            };

        } catch (error) {
            console.error(`获取实际模板字段失败:`, error);
            // 回退到预定义模板
            return {
                fields: this.getFallbackTemplateFields(type),
                headerRowIndex: 0,
                originalHeaders: []
            };
        }
    }

    // 判断是否为必需字段
    isRequiredField(headerStr) {
        const requiredKeywords = ['姓名', '身份证', '性别', '党组织名称'];
        return requiredKeywords.some(keyword => headerStr.includes(keyword));
    }

    // 获取回退模板（当无法读取实际文件时使用）
    getFallbackTemplate(type) {
        const fallbackTemplates = {
            '1': [
                ['姓名', '所属行业', '身份证号码', '性别', '出生日期', '民族', '年龄', '学历', '入党日期', '转正日期', '工作岗位', '人员类别', '是否农民工', '手机号码', '联系电话', '所在党支部', '现居住地']
            ],
            '4': [
                ['入党申请人名册', '', '', '', '', '', '', '', '', ''],
                ['序号', '姓名', '性别', '民族', '出生年月', '身份证号码', '学历', '单位、职务或职业', '递交入党申请间', '确定入党积极分子时间']
            ],
            '5': [
                ['发展党员名册', '', '', '', '', '', '', '', '', ''],
                ['姓名', '身份证号码', '性别', '出生日期', '民族', '籍贯', '年龄', '学历', '入党日期', '转正日期']
            ]
        };

        return fallbackTemplates[type] || fallbackTemplates['1'];
    }

    // 获取明细数据模板字段定义（基于实际模板文件）
    getDetailTemplateFields(type) {
        const templates = {
            '1': [ // 党员花名册 - 基于实际模板
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '性别', possibleNames: ['性别'], required: true },
                { name: '所属行业', possibleNames: ['所属行业', '行业'], required: false },
                { name: '出生日期', possibleNames: ['出生日期', '出生年月'], required: false },
                { name: '民族', possibleNames: ['民族'], required: false },
                { name: '年龄', possibleNames: ['年龄'], required: false },
                { name: '学历', possibleNames: ['学历', '文化程度'], required: false },
                { name: '入党日期', possibleNames: ['入党日期', '入党时间'], required: false },
                { name: '转正日期', possibleNames: ['转正日期', '转正时间'], required: false },
                { name: '工作岗位', possibleNames: ['工作岗位', '岗位', '职务'], required: false },
                { name: '人员类别', possibleNames: ['人员类别', '类别'], required: false },
                { name: '是否农民工', possibleNames: ['是否农民工', '农民工'], required: false },
                { name: '手机号码', possibleNames: ['手机号码', '手机号', '联系方式'], required: false },
                { name: '联系电话', possibleNames: ['联系电话', '电话'], required: false },
                { name: '所在党支部', possibleNames: ['所在党支部', '党支部', '支部'], required: false },
                { name: '现居住地', possibleNames: ['现居住地', '居住地', '住址'], required: false }
            ],
            '2': [ // 党组织名单
                { name: '党组织名称', possibleNames: ['党组织名称', '组织名称', '党支部名称'], required: true },
                { name: '党组织类型', possibleNames: ['党组织类型', '组织类型'], required: false },
                { name: '成立时间', possibleNames: ['成立时间', '成立日期'], required: false },
                { name: '党员人数', possibleNames: ['党员人数', '人数'], required: false }
            ],
            '4': [ // 入党申请人名册 - 基于实际模板
                { name: '序号', possibleNames: ['序号', '编号'], required: false },
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '性别', possibleNames: ['性别'], required: true },
                { name: '民族', possibleNames: ['民族'], required: false },
                { name: '出生年月', possibleNames: ['出生年月', '出生日期'], required: false },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '学历', possibleNames: ['学历', '文化程度'], required: false },
                { name: '单位职务或职业', possibleNames: ['单位、职务或职业', '单位职务或职业', '工作单位', '职务'], required: false },
                { name: '递交入党申请时间', possibleNames: ['递交入党申请间', '递交入党申请时间', '申请时间', '申请日期'], required: false },
                { name: '确定入党积极分子时间', possibleNames: ['确定入党积极分子时间', '积极分子时间'], required: false }
            ],
            '5': [ // 发展党员名册 - 基于实际模板
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '性别', possibleNames: ['性别'], required: true },
                { name: '出生日期', possibleNames: ['出生日期', '出生年月'], required: false },
                { name: '民族', possibleNames: ['民族'], required: false },
                { name: '籍贯', possibleNames: ['籍贯'], required: false },
                { name: '年龄', possibleNames: ['年龄'], required: false },
                { name: '学历', possibleNames: ['学历', '文化程度'], required: false },
                { name: '入党日期', possibleNames: ['入党日期', '入党时间', '发展时间'], required: false },
                { name: '转正日期', possibleNames: ['转正日期', '转正时间'], required: false }
            ],
            '6': [ // 转入党员名册
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '转入时间', possibleNames: ['转入时间', '转入日期'], required: false },
                { name: '原党组织', possibleNames: ['原党组织', '转出党组织'], required: false }
            ],
            '7': [ // 转出党员名册
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '转出时间', possibleNames: ['转出时间', '转出日期'], required: false },
                { name: '转入党组织', possibleNames: ['转入党组织', '接收党组织'], required: false }
            ],
            '10': [ // 死亡党员名册
                { name: '姓名', possibleNames: ['姓名'], required: true },
                { name: '身份证号码', possibleNames: ['身份证号码', '身份证号', '身份证'], required: true },
                { name: '死亡时间', possibleNames: ['死亡时间', '死亡日期'], required: false },
                { name: '死亡原因', possibleNames: ['死亡原因', '原因'], required: false }
            ]
        };

        return templates[type] || templates['1']; // 默认使用党员花名册模板
    }

    // 验证明细数据中的身份证号
    validateDetailIdCards(data, headers, startRow = 1) {
        const issues = [];
        const idCardIndex = this.findColumnIndex(headers, ['身份证号', '身份证号码', '身份证']);

        if (idCardIndex !== -1) {
            const invalidIds = [];

            for (let i = startRow; i <= Math.min(startRow + 5, data.length - 1); i++) {
                const idCard = data[i][idCardIndex];
                if (idCard && !this.isValidIdCardFormat(idCard)) {
                    invalidIds.push(`第${i + 1}行: ${idCard}`);
                }
            }

            if (invalidIds.length > 0) {
                issues.push(`身份证号格式有误: ${invalidIds.join(', ')}`);
            }
        }

        return issues;
    }

    // 验证明细数据中的日期格式
    validateDetailDateFormats(data, headers, templateFields, startRow = 1) {
        const issues = [];
        const dateFields = templateFields.filter(field =>
            field.name.includes('时间') || field.name.includes('日期')
        );

        dateFields.forEach(field => {
            const columnIndex = this.findColumnIndex(headers, field.possibleNames);
            if (columnIndex !== -1) {
                const invalidDates = [];

                for (let i = startRow; i <= Math.min(startRow + 5, data.length - 1); i++) {
                    const cellValue = data[i][columnIndex];
                    if (cellValue && !this.isValidDate(cellValue)) {
                        invalidDates.push(`第${i + 1}行: ${cellValue}`);
                    }
                }

                if (invalidDates.length > 0) {
                    issues.push(`"${field.name}"列日期格式有误: ${invalidDates.join(', ')}`);
                }
            }
        });

        return issues;
    }

    // 清理空行
    cleanEmptyRows(data) {
        if (!data || data.length === 0) return [];

        const headers = data[0];
        const cleanedData = [headers];

        for (let i = 1; i < data.length; i++) {
            const row = data[i];
            // 检查行是否为空（所有单元格都为空或null或undefined）
            const hasData = row.some(cell =>
                cell !== null && cell !== undefined && cell !== '' && cell.toString().trim() !== ''
            );

            if (hasData) {
                cleanedData.push(row);
            }
        }

        return cleanedData;
    }

    // 清除旧的明细数据
    async clearOldDetailData(type) {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readwrite');
            const store = transaction.objectStore('summaryData');
            const index = store.index('unit');
            const request = index.openCursor(IDBKeyRange.only(this.currentUnit));

            request.onsuccess = (event) => {
                const cursor = event.target.result;
                if (cursor) {
                    if (cursor.value.type === type) {
                        cursor.delete();
                    }
                    cursor.continue();
                } else {
                    resolve();
                }
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 汇总明细数据
    async summarizeDetailData(cleanedData, type, filename) {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readwrite');
            const store = transaction.objectStore('summaryData');

            // 获取单位全称
            const unitFullName = this.getUnitFullName(this.currentUnit);

            const records = cleanedData.slice(1).map((row, index) => {
                // 在每行数据前添加单位信息
                const enhancedRow = [this.currentUnit, unitFullName, ...row];

                return {
                    unit: this.currentUnit,
                    unitFullName: unitFullName,
                    type: type,
                    rowIndex: index,
                    data: enhancedRow, // 包含单位信息的增强数据
                    originalData: row, // 保留原始数据
                    filename: filename,
                    uploadTime: new Date().toISOString(),
                    processedTime: new Date().toISOString()
                };
            });

            let completed = 0;
            const total = records.length;

            if (total === 0) {
                resolve({ recordCount: 0 });
                return;
            }

            records.forEach(record => {
                const addRequest = store.add(record);
                addRequest.onsuccess = () => {
                    completed++;
                    if (completed === total) {
                        resolve({ recordCount: total });
                    }
                };
                addRequest.onerror = () => reject(addRequest.error);
            });
        });
    }

    // 获取单位全称
    getUnitFullName(shortName) {
        const select = document.getElementById('unitSelect');
        const option = Array.from(select.options).find(opt => opt.value === shortName);
        return option ? option.textContent : shortName;
    }

    // 单位管理功能
    toggleUnitManagementPanel() {
        const panel = document.getElementById('unitManagementPanel');
        panel.style.display = panel.style.display === 'none' ? 'block' : 'none';
    }

    async handleUnitFileUpload(input) {
        const file = input.files[0];
        if (!file) return;

        const status = document.getElementById('unitFileStatus');

        try {
            this.showProgress('正在读取单位文件...', 30);
            const data = await this.readExcelFile(file);

            if (data.length < 2) {
                throw new Error('文件数据不足，至少需要表头和一行数据');
            }

            // 验证文件格式
            const headers = data[0];
            if (headers.length < 2) {
                throw new Error('文件格式错误，需要至少两列：单位简称和单位全称');
            }

            this.showProgress('验证单位数据...', 60);

            // 处理单位数据
            const units = [];
            for (let i = 1; i < data.length; i++) {
                const row = data[i];
                if (row[0] && row[1]) { // 确保两列都有数据
                    units.push({
                        shortName: row[0].toString().trim(),
                        fullName: row[1].toString().trim()
                    });
                }
            }

            if (units.length === 0) {
                throw new Error('未找到有效的单位数据');
            }

            this.showProgress('处理完成', 100);
            this.hideProgress();

            // 保存到临时变量
            this.tempUnits = units;

            status.className = 'file-status success';
            status.innerHTML = `
                <div class="status-success">
                    <strong>✓ ${file.name} 读取成功</strong>
                    <div class="file-details">
                        <span>发现 ${units.length} 个单位</span>
                    </div>
                    <div class="unit-preview">
                        <strong>预览前3个单位：</strong>
                        ${units.slice(0, 3).map(unit =>
                `<div>• ${unit.shortName} - ${unit.fullName}</div>`
            ).join('')}
                        ${units.length > 3 ? `<div>... 还有${units.length - 3}个单位</div>` : ''}
                    </div>
                </div>
            `;

        } catch (error) {
            this.hideProgress();
            status.className = 'file-status error';
            status.innerHTML = `
                <div class="status-error">
                    <strong>✗ ${file.name} 处理失败</strong>
                    <div class="error-message">${error.message}</div>
                    <div class="error-suggestions">
                        <div class="suggestion-item">• 确保Excel文件包含表头行</div>
                        <div class="suggestion-item">• 第一列为单位简称，第二列为单位全称</div>
                        <div class="suggestion-item">• 检查文件是否有有效数据</div>
                    </div>
                </div>
            `;
        }
    }

    downloadUnitTemplate() {
        const templateData = [
            ['单位简称', '单位全称'],
            ['燕子山矿', '中共晋能控股煤业集团燕子山矿委员会'],
            ['示例矿1', '中共晋能控股煤业集团示例矿1委员会'],
            ['示例矿2', '中共晋能控股煤业集团示例矿2委员会']
        ];

        const workbook = XLSX.utils.book_new();
        const worksheet = XLSX.utils.aoa_to_sheet(templateData);
        XLSX.utils.book_append_sheet(workbook, worksheet, '单位列表');

        XLSX.writeFile(workbook, '单位列表模板.xlsx');

        alert('单位列表模板已下载！\n\n请按照模板格式填写：\n- 第一列：单位简称（用于系统内部标识）\n- 第二列：单位全称（显示给用户）');
    }

    async saveUnitList() {
        if (!this.tempUnits || this.tempUnits.length === 0) {
            alert('请先上传单位文件');
            return;
        }

        try {
            this.showProgress('正在保存单位列表...', 50);

            // 保存到IndexedDB
            await this.saveUnitsToDatabase(this.tempUnits);

            // 更新下拉列表
            this.updateUnitSelect(this.tempUnits);

            this.showProgress('保存完成', 100);
            this.hideProgress();

            alert(`单位列表更新成功！\n共保存 ${this.tempUnits.length} 个单位`);

            // 关闭管理面板
            this.toggleUnitManagementPanel();

            // 清理临时数据
            this.tempUnits = null;
            document.getElementById('unitFile').value = '';
            document.getElementById('unitFileStatus').innerHTML = '';

        } catch (error) {
            this.hideProgress();
            alert('保存失败: ' + error.message);
        }
    }

    async saveUnitsToDatabase(units) {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['units'], 'readwrite');
            const store = transaction.objectStore('units');

            // 清除旧的单位数据
            const clearRequest = store.clear();
            clearRequest.onsuccess = () => {
                // 添加新的单位数据
                let completed = 0;
                units.forEach(unit => {
                    const addRequest = store.add({
                        name: unit.shortName,
                        fullName: unit.fullName,
                        updateTime: new Date().toISOString()
                    });
                    addRequest.onsuccess = () => {
                        completed++;
                        if (completed === units.length) {
                            resolve();
                        }
                    };
                    addRequest.onerror = () => reject(addRequest.error);
                });
            };
            clearRequest.onerror = () => reject(clearRequest.error);
        });
    }

    updateUnitSelect(units) {
        const select = document.getElementById('unitSelect');
        if (!select) {
            console.warn('⚠️ 找不到单位选择下拉框');
            return;
        }

        // 保存当前选择（可能来自会话状态）
        const currentValue = select.value || this.currentUnit;
        console.log('📋 更新单位选项，当前值:', currentValue);

        // 清空现有选项（保留第一个默认选项）
        select.innerHTML = '<option value="">请选择单位</option>';

        // 添加新选项
        units.forEach(unit => {
            const option = document.createElement('option');
            option.value = unit.shortName;
            option.textContent = unit.fullName;
            select.appendChild(option);
        });

        console.log('📋 已添加单位选项:', units.map(u => u.shortName));

        // 恢复之前的选择（如果还存在）
        if (currentValue && units.some(unit => unit.shortName === currentValue)) {
            select.value = currentValue;
            this.currentUnit = currentValue;
            console.log('✅ 恢复单位选择:', currentValue);
        }
    }

    async loadUnitsFromDatabase() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['units'], 'readonly');
            const store = transaction.objectStore('units');
            const request = store.getAll();

            request.onsuccess = () => {
                const units = request.result.map(item => ({
                    shortName: item.name,
                    fullName: item.fullName
                }));
                resolve(units);
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 验证基础数据模板（第二步）
    async validateBaseTemplate(data, type) {
        const templateFiles = {
            'local': '表格/党员列表(导出数据).xls',
            'national': '表格/中共晋能控股煤业集团燕子山矿委员会.xls'
        };

        const templateFile = templateFiles[type];
        if (!templateFile) {
            throw new Error(`未找到${type}类型的模板文件`);
        }

        try {
            // 读取模板文件
            const response = await fetch(templateFile);
            if (!response.ok) {
                throw new Error(`无法读取模板文件: ${templateFile}`);
            }

            const arrayBuffer = await response.arrayBuffer();
            const templateData = new Uint8Array(arrayBuffer);
            const workbook = XLSX.read(templateData, { type: 'array' });
            const firstSheet = workbook.Sheets[workbook.SheetNames[0]];
            const templateJsonData = XLSX.utils.sheet_to_json(firstSheet, { header: 1 });

            // 过滤空行
            const filteredTemplateData = templateJsonData.filter(row =>
                row.some(cell => cell !== null && cell !== undefined && cell !== '')
            );

            if (filteredTemplateData.length === 0) {
                throw new Error('模板文件为空');
            }

            // 获取模板表头
            const templateHeaders = filteredTemplateData[0];
            const userHeaders = data[0];

            // 严格比对字段
            this.validateBaseFieldOrder(userHeaders, templateHeaders, type, templateFile);

        } catch (error) {
            if (error.message.includes('fetch')) {
                console.warn(`无法读取模板文件 ${templateFile}，使用预定义验证`);
                // 使用预定义的字段验证
                this.validateBaseFieldOrderFallback(data[0], type);
            } else {
                throw error;
            }
        }
    }

    // 严格验证基础数据字段顺序
    validateBaseFieldOrder(userHeaders, templateHeaders, type, templateFile) {
        const issues = [];

        // 清理表头数据
        const cleanUserHeaders = userHeaders.map(h => (h || '').toString().trim()).filter(h => h !== '');
        const cleanTemplateHeaders = templateHeaders.map(h => (h || '').toString().trim()).filter(h => h !== '');

        // 检查字段数量
        if (cleanUserHeaders.length !== cleanTemplateHeaders.length) {
            issues.push(`字段数量不匹配：用户文件有${cleanUserHeaders.length}个字段，模板要求${cleanTemplateHeaders.length}个字段`);
        }

        // 逐个检查字段名称和顺序
        const maxLength = Math.max(cleanUserHeaders.length, cleanTemplateHeaders.length);
        for (let i = 0; i < maxLength; i++) {
            const userHeader = cleanUserHeaders[i] || '';
            const templateHeader = cleanTemplateHeaders[i] || '';

            if (userHeader !== templateHeader) {
                if (i < cleanUserHeaders.length && i < cleanTemplateHeaders.length) {
                    issues.push(`第${i + 1}个字段不匹配：用户文件为"${userHeader}"，模板要求"${templateHeader}"`);
                } else if (i >= cleanUserHeaders.length) {
                    issues.push(`缺少第${i + 1}个字段："${templateHeader}"`);
                } else {
                    issues.push(`多余的第${i + 1}个字段："${userHeader}"`);
                }
            }
        }

        // 如果有错误，抛出异常
        if (issues.length > 0) {
            const errorMessage = [
                `${type === 'local' ? '单机花名' : '全国花名'}模板验证失败：`,
                ...issues,
                `\n模板文件路径：${templateFile}`,
                `期望的完整字段顺序：\n${cleanTemplateHeaders.map((h, i) => `${i + 1}. ${h}`).join('\n')}`,
                `\n请确保您的Excel文件字段顺序与模板文件完全一致！`
            ].join('\n');

            throw new Error(errorMessage);
        }
    }

    // 预定义字段验证（当无法读取模板文件时使用）
    validateBaseFieldOrderFallback(userHeaders, type) {
        const expectedFields = {
            'local': ['姓名', '身份证号', '性别', '入党时间'], // 简化的必要字段
            'national': ['姓名', '身份证号码', '性别', '入党日期'] // 简化的必要字段
        };

        const required = expectedFields[type] || [];
        const missing = required.filter(field =>
            !userHeaders.some(header =>
                (header || '').toString().includes(field)
            )
        );

        if (missing.length > 0) {
            throw new Error(`缺少必要字段: ${missing.join(', ')}`);
        }
    }

    // 获取错误建议
    getErrorSuggestions(errorMessage) {
        const suggestions = [];

        if (errorMessage.includes('Excel文件格式错误')) {
            suggestions.push('请确保文件是有效的Excel格式（.xlsx或.xls）');
            suggestions.push('尝试用Excel重新保存文件');
        }

        if (errorMessage.includes('文件读取失败')) {
            suggestions.push('请检查文件是否损坏');
            suggestions.push('尝试重新下载或生成文件');
        }

        if (errorMessage.includes('身份证')) {
            suggestions.push('请确保表格包含"身份证号"或"身份证号码"列');
            suggestions.push('检查列名是否正确，不要有多余的空格');
        }

        if (suggestions.length === 0) {
            suggestions.push('请检查文件格式是否正确');
            suggestions.push('确保文件包含必要的数据列');
        }

        return suggestions.map(s => `<div class="suggestion-item">• ${s}</div>`).join('');
    }

    // 获取必要字段
    getRequiredFields(type) {
        const fields = {
            local: ['姓名', '身份证', '性别'],
            national: ['姓名', '身份证', '性别'],
            detail: ['姓名', '身份证']
        };
        return fields[type] || fields.detail;
    }

    // 查找列索引
    findColumnIndex(headers, keywords) {
        for (let i = 0; i < headers.length; i++) {
            const header = headers[i]?.toString().trim() || '';
            if (keywords.some(keyword => {
                // 精确匹配或包含匹配
                return header === keyword || header.includes(keyword);
            })) {
                console.log(`找到列 "${keywords.join('/')}" 在索引 ${i}: "${header}"`);
                return i;
            }
        }
        console.warn(`未找到列: ${keywords.join('/')}`);
        return -1;
    }

    // 验证日期格式
    validateDateFormats(data, headers) {
        const dateColumns = [];

        // 查找可能的日期列
        headers.forEach((header, index) => {
            const headerStr = header?.toString() || '';
            if (headerStr.includes('时间') || headerStr.includes('日期') ||
                headerStr.includes('出生') || headerStr.includes('入党')) {
                dateColumns.push(index);
            }
        });

        // 验证日期格式
        for (let i = 1; i < Math.min(data.length, 10); i++) { // 只检查前10行
            dateColumns.forEach(colIndex => {
                const cellValue = data[i][colIndex];
                if (cellValue && !this.isValidDate(cellValue)) {
                    console.warn(`第${i + 1}行第${colIndex + 1}列日期格式可能有误: ${cellValue}`);
                }
            });
        }
    }

    // 验证日期格式
    isValidDate(value) {
        if (!value) return true;

        const dateStr = value.toString();
        const datePatterns = [
            /^\d{4}-\d{1,2}-\d{1,2}$/,
            /^\d{4}\/\d{1,2}\/\d{1,2}$/,
            /^\d{4}\.\d{1,2}\.\d{1,2}$/,
            /^\d{4}年\d{1,2}月\d{1,2}日$/
        ];

        return datePatterns.some(pattern => pattern.test(dateStr)) ||
            !isNaN(Date.parse(dateStr));
    }

    // 更新比对按钮状态
    updateCompareButton() {
        const btn = document.getElementById('compareBtn');
        const isReady = this.currentUnit && this.localData && this.nationalData;

        console.log('更新比对按钮状态:', {
            currentUnit: this.currentUnit,
            hasLocalData: !!this.localData,
            hasNationalData: !!this.nationalData,
            isReady: isReady
        });

        btn.disabled = !isReady;

        if (isReady) {
            btn.style.opacity = '1';
            btn.style.cursor = 'pointer';
        } else {
            btn.style.opacity = '0.6';
            btn.style.cursor = 'not-allowed';
        }
    }

    // 比对数据
    async compareData() {
        if (!this.localData || !this.nationalData) return;

        this.showProgress('正在比对数据...', 0);

        try {
            const localHeaders = this.localData[0];
            const nationalHeaders = this.nationalData[0];

            const localIdIndex = this.findColumnIndex(localHeaders, ['身份证', '身份证号']);
            const nationalIdIndex = this.findColumnIndex(nationalHeaders, ['身份证', '身份证号']);

            if (localIdIndex === -1 || nationalIdIndex === -1) {
                throw new Error('未找到身份证号列');
            }

            // 创建身份证号映射
            const localMap = new Map();
            const nationalMap = new Map();

            this.showProgress('建立数据索引...', 30);

            // 建立本地数据映射
            for (let i = 1; i < this.localData.length; i++) {
                const idCard = this.normalizeIdCard(this.localData[i][localIdIndex]);
                if (idCard) {
                    localMap.set(idCard, this.localData[i]);
                }
            }

            this.showProgress('建立数据索引...', 60);

            // 建立全国数据映射
            for (let i = 1; i < this.nationalData.length; i++) {
                const idCard = this.normalizeIdCard(this.nationalData[i][nationalIdIndex]);
                if (idCard) {
                    nationalMap.set(idCard, this.nationalData[i]);
                }
            }

            this.showProgress('执行数据比对...', 80);

            // 执行比对
            const results = this.performComparison(localMap, nationalMap, localHeaders, nationalHeaders);

            this.showProgress('比对完成', 100);
            this.hideProgress();

            // 保存比对结果
            this.compareResults = results;

            // 显示比对结果
            this.displayCompareResults(results);

            // 保存比对结果到数据库
            await this.saveCompareResults(results);

        } catch (error) {
            this.hideProgress();
            this.showError('比对失败: ' + error.message);
        }
    }

    // 标准化身份证号
    normalizeIdCard(idCard) {
        if (!idCard) return null;
        return idCard.toString().trim().replace(/[^\dXx]/g, '').toUpperCase();
    }

    // 执行比对
    performComparison(localMap, nationalMap, localHeaders, nationalHeaders) {
        const results = {
            total: localMap.size + nationalMap.size,
            matched: 0,
            localOnly: [],
            nationalOnly: [],
            differences: [],
            detailedDifferences: {
                '姓名': [],
                '性别': [],
                '民族': [],
                '出生日期': [],
                '学历': [],
                '入党时间': [],
                '个人身份': [],
                '人员类别': []
            }
        };

        // 预处理数据，添加计算字段
        const processedLocalMap = new Map();
        const processedNationalMap = new Map();

        localMap.forEach((row, idCard) => {
            const processedRow = this.processRowData(row, localHeaders, 'local');
            processedLocalMap.set(idCard, processedRow);
        });

        nationalMap.forEach((row, idCard) => {
            const processedRow = this.processRowData(row, nationalHeaders, 'national');
            processedNationalMap.set(idCard, processedRow);
        });

        // 查找匹配和差异
        processedLocalMap.forEach((localRow, idCard) => {
            if (processedNationalMap.has(idCard)) {
                results.matched++;
                const nationalRow = processedNationalMap.get(idCard);

                // 详细字段比对
                const fieldDifferences = this.compareDetailedFields(localRow, nationalRow, idCard);

                if (fieldDifferences.length > 0) {
                    results.differences.push({
                        idCard,
                        localRow,
                        nationalRow,
                        differences: fieldDifferences
                    });

                    // 按字段分类存储差异
                    fieldDifferences.forEach(diff => {
                        if (results.detailedDifferences[diff.field]) {
                            results.detailedDifferences[diff.field].push({
                                姓名: localRow.姓名 || nationalRow.姓名,
                                身份证号: idCard,
                                单机表信息: diff.local,
                                全国表信息: diff.national
                            });
                        }
                    });
                }

                processedNationalMap.delete(idCard); // 标记为已处理
            } else {
                results.localOnly.push({
                    idCard,
                    row: localRow,
                    processedRow: localRow
                });
            }
        });

        // 剩余的全国数据为仅在全国存在
        processedNationalMap.forEach((row, idCard) => {
            results.nationalOnly.push({
                idCard,
                row: row,
                processedRow: row
            });
        });

        return results;
    }

    // 处理行数据，添加计算字段
    processRowData(row, headers, type) {
        const processedRow = {};

        // 基本字段映射
        const fieldMappings = {
            local: {
                '姓名': ['姓名'],
                '身份证号': ['身份证号', '身份证'],
                '性别': ['性别'],
                '民族': ['民族'],
                '出生日期': ['出生日期', '出生年月'],
                '学历': ['学历'],
                '入党时间': ['入党时间', '入党日期'],
                '个人身份': ['个人身份', '工作岗位', '岗位'],
                '人员类别': ['人员类别']
            },
            national: {
                '姓名': ['姓名'],
                '身份证号': ['身份证号码', '身份证号', '身份证'],
                '性别': ['性别'],
                '民族': ['民族'],
                '出生日期': ['出生日期', '出生年月'],
                '学历': ['学历'],
                '入党时间': ['入党日期', '入党时间'],
                '个人身份': ['工作岗位', '个人身份', '岗位'],
                '人员类别': ['人员类别']
            }
        };

        const mappings = fieldMappings[type];

        // 提取基本字段
        Object.keys(mappings).forEach(field => {
            const possibleColumns = mappings[field];
            for (let col of possibleColumns) {
                const index = this.findColumnIndex(headers, [col]);
                if (index !== -1 && row[index] !== undefined && row[index] !== null) {
                    processedRow[field] = row[index]?.toString().trim();
                    break;
                }
            }
        });

        // 计算年龄（从身份证号提取）
        if (processedRow['身份证号']) {
            const idCard = processedRow['身份证号'];
            if (idCard.length >= 14) {
                try {
                    const birthStr = idCard.substring(6, 14);
                    const birthYear = parseInt(birthStr.substring(0, 4));
                    const birthMonth = parseInt(birthStr.substring(4, 6));
                    const birthDay = parseInt(birthStr.substring(6, 8));

                    const birthDate = new Date(birthYear, birthMonth - 1, birthDay);
                    const currentDate = new Date('2024-12-31');

                    let age = currentDate.getFullYear() - birthDate.getFullYear();
                    const monthDiff = currentDate.getMonth() - birthDate.getMonth();

                    if (monthDiff < 0 || (monthDiff === 0 && currentDate.getDate() < birthDate.getDate())) {
                        age--;
                    }

                    processedRow['年龄'] = age;
                } catch (e) {
                    processedRow['年龄'] = '计算失败';
                }
            }
        }

        // 计算党龄
        if (processedRow['入党时间']) {
            try {
                const joinDate = new Date(processedRow['入党时间']);
                const currentDate = new Date('2024-12-31');

                let partyAge = currentDate.getFullYear() - joinDate.getFullYear();
                const monthDiff = currentDate.getMonth() - joinDate.getMonth();

                if (monthDiff < 0 || (monthDiff === 0 && currentDate.getDate() < joinDate.getDate())) {
                    partyAge--;
                }

                processedRow['党龄'] = Math.max(0, partyAge);
            } catch (e) {
                processedRow['党龄'] = '计算失败';
            }
        }

        // 判断人员类别（如果没有提供的话）
        if (!processedRow['人员类别'] && processedRow['入党时间']) {
            const joinYear = new Date(processedRow['入党时间']).getFullYear();
            processedRow['人员类别'] = joinYear >= 2024 ? '预备党员' : '正式党员';
        }

        return processedRow;
    }

    // 详细字段比对
    compareDetailedFields(localRow, nationalRow, idCard) {
        const differences = [];
        const fieldsToCompare = ['姓名', '性别', '民族', '出生日期', '学历', '入党时间', '个人身份', '人员类别'];

        fieldsToCompare.forEach(field => {
            const localValue = localRow[field] || '';
            const nationalValue = nationalRow[field] || '';

            // 标准化比较值
            const normalizedLocal = this.normalizeValue(localValue, field);
            const normalizedNational = this.normalizeValue(nationalValue, field);

            if (normalizedLocal !== normalizedNational) {
                differences.push({
                    field: field,
                    local: localValue,
                    national: nationalValue
                });
            }
        });

        return differences;
    }

    // 标准化值用于比较
    normalizeValue(value, field) {
        if (!value) return '';

        const strValue = value.toString().trim();

        // 日期字段特殊处理
        if (field === '出生日期' || field === '入党时间') {
            try {
                const date = new Date(strValue);
                if (!isNaN(date.getTime())) {
                    return date.toISOString().split('T')[0]; // YYYY-MM-DD格式
                }
            } catch (e) {
                // 如果无法解析为日期，返回原值
            }
        }

        return strValue;
    }

    // 显示比对结果
    displayCompareResults(results) {
        const resultArea = document.getElementById('compareResult');
        resultArea.className = 'result-area show success';

        // 计算各类差异统计
        const diffStats = Object.entries(results.detailedDifferences)
            .filter(([field, diffs]) => diffs.length > 0)
            .map(([field, diffs]) => `<li>${field}差异: ${diffs.length}人</li>`)
            .join('');

        resultArea.innerHTML = `
            <h3>数据比对结果</h3>
            <div class="compare-summary">
                <div class="stats-grid">
                    <div class="stat-item">
                        <strong>单机库总数:</strong> ${results.localOnly.length + results.matched}
                    </div>
                    <div class="stat-item">
                        <strong>全国库总数:</strong> ${results.nationalOnly.length + results.matched}
                    </div>
                    <div class="stat-item">
                        <strong>匹配记录:</strong> ${results.matched}
                    </div>
                    <div class="stat-item">
                        <strong>单机多:</strong> ${results.localOnly.length}人
                    </div>
                    <div class="stat-item">
                        <strong>单机少:</strong> ${results.nationalOnly.length}人
                    </div>
                    <div class="stat-item">
                        <strong>信息差异:</strong> ${results.differences.length}人
                    </div>
                </div>
            </div>

            ${results.localOnly.length > 0 ? `
                <div class="diff-section">
                    <h4>单机多的人员 (${results.localOnly.length}人)</h4>
                    <div class="diff-table-container">
                        <table class="data-table">
                            <thead>
                                <tr>
                                    <th>姓名</th>
                                    <th>身份证号</th>
                                    <th>性别</th>
                                    <th>年龄</th>
                                    <th>入党时间</th>
                                    <th>党龄</th>
                                </tr>
                            </thead>
                            <tbody>
                                ${results.localOnly.slice(0, 10).map(item => `
                                    <tr>
                                        <td>${item.processedRow.姓名 || '-'}</td>
                                        <td>${item.idCard}</td>
                                        <td>${item.processedRow.性别 || '-'}</td>
                                        <td>${item.processedRow.年龄 || '-'}</td>
                                        <td>${item.processedRow.入党时间 || '-'}</td>
                                        <td>${item.processedRow.党龄 || '-'}</td>
                                    </tr>
                                `).join('')}
                                ${results.localOnly.length > 10 ? `<tr><td colspan="6">... 还有${results.localOnly.length - 10}人，详见导出文件</td></tr>` : ''}
                            </tbody>
                        </table>
                    </div>
                </div>
            ` : ''}

            ${results.nationalOnly.length > 0 ? `
                <div class="diff-section">
                    <h4>单机少的人员 (${results.nationalOnly.length}人)</h4>
                    <div class="diff-table-container">
                        <table class="data-table">
                            <thead>
                                <tr>
                                    <th>姓名</th>
                                    <th>身份证号</th>
                                    <th>性别</th>
                                    <th>年龄</th>
                                    <th>入党时间</th>
                                    <th>党龄</th>
                                </tr>
                            </thead>
                            <tbody>
                                ${results.nationalOnly.slice(0, 10).map(item => `
                                    <tr>
                                        <td>${item.processedRow.姓名 || '-'}</td>
                                        <td>${item.idCard}</td>
                                        <td>${item.processedRow.性别 || '-'}</td>
                                        <td>${item.processedRow.年龄 || '-'}</td>
                                        <td>${item.processedRow.入党时间 || '-'}</td>
                                        <td>${item.processedRow.党龄 || '-'}</td>
                                    </tr>
                                `).join('')}
                                ${results.nationalOnly.length > 10 ? `<tr><td colspan="6">... 还有${results.nationalOnly.length - 10}人，详见导出文件</td></tr>` : ''}
                            </tbody>
                        </table>
                    </div>
                </div>
            ` : ''}

            ${diffStats ? `
                <div class="diff-section">
                    <h4>信息差异统计</h4>
                    <ul class="diff-stats">
                        ${diffStats}
                    </ul>
                    <button class="btn btn-info" onclick="this.parentElement.querySelector('.detailed-diffs').style.display = this.parentElement.querySelector('.detailed-diffs').style.display === 'none' ? 'block' : 'none'">
                        查看详细差异
                    </button>
                    <div class="detailed-diffs" style="display: none;">
                        ${this.generateDetailedDifferencesHTML(results.detailedDifferences)}
                    </div>
                </div>
            ` : ''}

            <div class="result-actions">
                <button class="btn btn-primary" onclick="window.partyDataManager.exportCompareResults()">
                    导出比对结果
                </button>
                ${results.differences.length === 0 && results.localOnly.length === 0 && results.nationalOnly.length === 0 ?
                '<p style="color: green; margin-top: 15px;">✓ 数据比对无差异，可以继续上传明细数据</p>' :
                '<p style="color: orange; margin-top: 15px;">⚠ 发现数据差异，建议先核实基础数据后再继续</p>'
            }
            </div>
        `;

        // 启用明细数据上传（即使有差异也可以继续）
        document.querySelector('.detail-data-upload').style.opacity = '1';
        document.querySelector('.detail-data-upload').style.pointerEvents = 'auto';
    }

    // 生成详细差异HTML
    generateDetailedDifferencesHTML(detailedDifferences) {
        let html = '';

        Object.entries(detailedDifferences).forEach(([field, diffs]) => {
            if (diffs.length > 0) {
                html += `
                    <div class="field-diff">
                        <h5>${field}差异 (${diffs.length}人)</h5>
                        <table class="data-table">
                            <thead>
                                <tr>
                                    <th>姓名</th>
                                    <th>身份证号</th>
                                    <th>单机库信息</th>
                                    <th>全国库信息</th>
                                </tr>
                            </thead>
                            <tbody>
                                ${diffs.slice(0, 5).map(diff => `
                                    <tr>
                                        <td>${diff.姓名}</td>
                                        <td>${diff.身份证号}</td>
                                        <td>${diff.单机表信息}</td>
                                        <td>${diff.全国表信息}</td>
                                    </tr>
                                `).join('')}
                                ${diffs.length > 5 ? `<tr><td colspan="4">... 还有${diffs.length - 5}人，详见导出文件</td></tr>` : ''}
                            </tbody>
                        </table>
                    </div>
                `;
            }
        });

        return html;
    }

    // 处理明细文件上传
    async handleDetailFileUpload(input, type) {
        const file = input.files[0];
        if (!file) return;

        const statusElement = input.nextElementSibling;

        try {
            // 第一步：读取文件
            this.showProgress(`正在读取${this.getTypeLabel(type)}文件...`, 10);
            const data = await this.readExcelFile(file);

            // 第二步：模板比对验证
            this.showProgress('正在进行模板比对...', 30);
            const validationResult = await this.validateDetailTemplate(data, type);

            if (!validationResult.isValid) {
                this.hideProgress();
                statusElement.className = 'detail-status error';
                statusElement.innerHTML = `
                    <div class="status-error">
                        <strong>✗ ${file.name} 模板验证失败</strong>
                        <div class="validation-issues">
                            ${validationResult.issues.map(issue => `<div class="issue-item">• ${issue}</div>`).join('')}
                        </div>
                        <div class="error-suggestions">
                            <div class="suggestion-item">• 请检查文件是否使用了正确的模板格式</div>
                            <div class="suggestion-item">• 确保列名与模板完全一致</div>
                            <div class="suggestion-item">• 检查日期格式是否标准</div>
                        </div>
                    </div>
                `;
                return;
            }

            // 第三步：数据清理（去除空行）
            this.showProgress('正在清理数据...', 50);
            const cleanedData = this.cleanEmptyRows(data);

            if (cleanedData.length <= 1) {
                this.hideProgress();
                statusElement.className = 'detail-status error';
                statusElement.innerHTML = `
                    <div class="status-error">
                        <strong>✗ ${file.name} 数据为空</strong>
                        <div class="error-message">文件中没有有效的数据行</div>
                    </div>
                `;
                return;
            }

            // 第四步：清除该类型的旧数据
            this.showProgress('正在清除旧数据...', 70);
            await this.clearOldDetailData(type);

            // 第五步：汇总新数据
            this.showProgress('正在汇总数据...', 85);
            const summaryResult = await this.summarizeDetailData(cleanedData, type, file.name);

            this.showProgress('保存完成', 100);
            this.hideProgress();

            // 显示成功结果
            statusElement.className = 'detail-status success';
            statusElement.innerHTML = `
                <div class="status-success">
                    <strong>✓ ${file.name} 处理完成</strong>
                    <div class="file-details">
                        <span>原始数据: ${data.length - 1} 行</span>
                        <span>有效数据: ${cleanedData.length - 1} 行</span>
                        <span>汇总记录: ${summaryResult.recordCount} 条</span>
                    </div>
                    ${validationResult.warnings.length > 0 ? `
                        <div class="validation-warnings">
                            <strong>注意事项:</strong>
                            ${validationResult.warnings.map(warning => `<div class="warning-item">• ${warning}</div>`).join('')}
                        </div>
                    ` : ''}
                </div>
            `;

            // 更新统计信息
            console.log('📊 开始更新统计信息...');
            await this.updateStatistics();
            console.log('✅ 统计信息更新完成');

            // 显示数据更新通知
            this.showDataUpdateNotification(file.name, summaryResult.recordCount);

            // 滚动到统计区域并高亮显示
            setTimeout(() => {
                const statsSection = document.querySelector('.statistics');
                if (statsSection) {
                    statsSection.classList.add('highlight');
                    statsSection.scrollIntoView({ behavior: 'smooth', block: 'start' });
                    console.log('📍 已滚动到统计区域');

                    // 3秒后移除高亮
                    setTimeout(() => {
                        statsSection.classList.remove('highlight');
                    }, 3000);
                }
            }, 500);

        } catch (error) {
            this.hideProgress();
            statusElement.className = 'detail-status error';
            statusElement.innerHTML = `
                <div class="status-error">
                    <strong>✗ ${file.name} 处理失败</strong>
                    <div class="error-message">${error.message}</div>
                    <div class="error-suggestions">
                        ${this.getErrorSuggestions(error.message)}
                    </div>
                </div>
            `;
        }
    }

    // 显示数据更新通知
    showDataUpdateNotification(filename, recordCount) {
        // 创建通知元素
        const notification = document.createElement('div');
        notification.className = 'new-data-notification';
        notification.innerHTML = `
            <div style="display: flex; align-items: center;">
                <span style="font-size: 1.2rem; margin-right: 10px;">✅</span>
                <div>
                    <div style="font-weight: bold;">数据上传成功！</div>
                    <div style="font-size: 0.9rem; opacity: 0.9;">
                        ${filename} - ${recordCount} 条记录
                    </div>
                    <div style="font-size: 0.8rem; opacity: 0.8;">
                        统计结果已更新，请查看第四步
                    </div>
                </div>
            </div>
        `;

        // 添加到页面
        document.body.appendChild(notification);

        // 3秒后自动消失
        setTimeout(() => {
            notification.classList.add('fade-out');
            setTimeout(() => {
                if (notification.parentNode) {
                    notification.parentNode.removeChild(notification);
                }
            }, 500);
        }, 3000);

        // 点击关闭
        notification.addEventListener('click', () => {
            notification.classList.add('fade-out');
            setTimeout(() => {
                if (notification.parentNode) {
                    notification.parentNode.removeChild(notification);
                }
            }, 500);
        });
    }

    // 上传示例数据（用于测试）
    async uploadSampleData() {
        if (!this.currentUnit) {
            alert('请先选择单位');
            return;
        }

        console.log('🧪 开始上传示例数据...');

        try {
            // 示例党员数据
            const partyMemberData = [
                ['姓名', '身份证号', '性别', '入党时间', '党组织'],
                ['张三', '140203199001011234', '男', '2020-01-01', '第一党支部'],
                ['李四', '140203199002021235', '女', '2019-05-15', '第一党支部'],
                ['王五', '140203199003031236', '男', '2021-03-10', '第二党支部'],
                ['赵六', '140203199004041237', '女', '2020-08-20', '第二党支部'],
                ['孙七', '140203199005051238', '男', '2022-01-15', '机关党委']
            ];

            // 示例党组织数据
            const organizationData = [
                ['组织名称', '组织类型', '成立时间', '负责人'],
                ['第一党支部', '党支部', '2018-01-01', '张三'],
                ['第二党支部', '党支部', '2019-01-01', '李四'],
                ['机关党委', '党委', '2017-01-01', '王五'],
                ['青年党总支', '党总支', '2020-01-01', '赵六']
            ];

            // 示例申请人数据
            const applicantData = [
                ['姓名', '身份证号', '申请时间', '推荐人'],
                ['钱八', '140203199006061239', '2023-01-01', '张三'],
                ['周九', '140203199007071240', '2023-02-01', '李四'],
                ['吴十', '140203199008081241', '2023-03-01', '王五']
            ];

            // 上传党员数据
            const result1 = await this.summarizeDetailData(partyMemberData, '1', '示例党员数据.xlsx');
            console.log('✅ 党员数据上传成功:', result1.recordCount);

            // 上传党组织数据
            const result2 = await this.summarizeDetailData(organizationData, '2', '示例党组织数据.xlsx');
            console.log('✅ 党组织数据上传成功:', result2.recordCount);

            // 上传申请人数据
            const result3 = await this.summarizeDetailData(applicantData, '4', '示例申请人数据.xlsx');
            console.log('✅ 申请人数据上传成功:', result3.recordCount);

            // 更新统计
            await this.updateStatistics();

            // 显示成功消息
            this.showDataUpdateNotification('示例数据上传完成', result1.recordCount + result2.recordCount + result3.recordCount);

            console.log('🎉 示例数据上传完成');

        } catch (error) {
            console.error('❌ 示例数据上传失败:', error);
            alert('示例数据上传失败: ' + error.message);
        }
    }

    // 检查数据库状态
    async checkDatabaseStatus() {
        if (!this.db) {
            alert('数据库未初始化');
            return;
        }

        try {
            const transaction = this.db.transaction(['summaryData'], 'readonly');
            const store = transaction.objectStore('summaryData');
            const countRequest = store.count();

            countRequest.onsuccess = () => {
                const totalRecords = countRequest.result;
                console.log(`📊 数据库状态检查:`);
                console.log(`- 总记录数: ${totalRecords}`);

                if (totalRecords === 0) {
                    alert('数据库中暂无数据。请上传明细数据或使用"上传示例数据"功能。');
                } else {
                    // 获取详细信息
                    const getAllRequest = store.getAll();
                    getAllRequest.onsuccess = () => {
                        const records = getAllRequest.result;
                        const unitStats = {};

                        records.forEach(record => {
                            if (!unitStats[record.unit]) {
                                unitStats[record.unit] = {};
                            }
                            if (!unitStats[record.unit][record.type]) {
                                unitStats[record.unit][record.type] = 0;
                            }
                            unitStats[record.unit][record.type]++;
                        });

                        console.log('📋 各单位数据统计:', unitStats);

                        let message = `数据库中共有 ${totalRecords} 条记录\n\n各单位数据分布:\n`;
                        Object.entries(unitStats).forEach(([unit, types]) => {
                            message += `\n${unit}:\n`;
                            Object.entries(types).forEach(([type, count]) => {
                                const typeName = {
                                    '1': '党员数据',
                                    '2': '党组织数据',
                                    '4': '申请人数据',
                                    '5': '发展党员数据',
                                    '6': '转入党员数据',
                                    '7': '转出党员数据',
                                    '10': '死亡党员数据'
                                }[type] || `类型${type}`;
                                message += `  - ${typeName}: ${count} 条\n`;
                            });
                        });

                        alert(message);
                    };
                }
            };

            countRequest.onerror = () => {
                console.error('❌ 数据库查询失败');
                alert('数据库查询失败');
            };

        } catch (error) {
            console.error('❌ 数据库状态检查失败:', error);
            alert('数据库状态检查失败: ' + error.message);
        }
    }

    // 初始化默认单位数据
    async initializeDefaultUnits() {
        console.log('🔧 初始化默认单位数据...');

        const defaultUnits = [
            { shortName: '原煤队党支部', fullName: '原煤队党支部' },
            { shortName: '后勤中心党总支', fullName: '后勤中心党总支' },
            { shortName: '后勤中心（公寓）', fullName: '后勤中心（公寓）' },
            { shortName: '后勤中心（基本建设）', fullName: '后勤中心（基本建设）' },
            { shortName: '测试单位A', fullName: '测试单位A' },
            { shortName: '测试单位B', fullName: '测试单位B' },
            { shortName: '测试单位C', fullName: '测试单位C' }
        ];

        try {
            await this.saveUnitsToDatabase(defaultUnits);
            console.log('✅ 默认单位数据初始化成功');

            // 重新加载单位列表
            const units = await this.loadUnitsFromDatabase();
            if (units.length > 0) {
                this.updateUnitSelect(units);
                console.log('✅ 单位列表已更新:', units.length, '个单位');

                // 尝试恢复会话状态
                setTimeout(() => {
                    this.restoreSessionStateAfterUnitsLoaded();
                }, 100);
            }
        } catch (error) {
            console.error('❌ 初始化默认单位失败:', error);
        }
    }

    // 密码验证和权限控制
    promptAdminPassword() {
        const password = prompt('请输入管理员密码：');
        if (password === this.adminPassword) {
            this.isAdmin = true;
            sessionStorage.setItem('adminAuth', 'true');
            // 刷新统计显示以显示管理员按钮
            this.updateStatistics();
            alert('管理员权限验证成功！');
            return true;
        } else if (password !== null) {
            alert('密码错误！');
        }
        return false;
    }

    // 检查管理员权限
    checkAdminPermission() {
        // 检查会话存储中的权限状态
        if (sessionStorage.getItem('adminAuth') === 'true') {
            this.isAdmin = true;
            return true;
        }
        return false;
    }

    // 注销管理员权限
    logoutAdmin() {
        this.isAdmin = false;
        sessionStorage.removeItem('adminAuth');
        this.updateButtonVisibility();
        console.log('管理员权限已注销');
    }

    // 更新按钮可见性
    updateButtonVisibility() {
        const exportBtn = document.getElementById('exportBtn');
        const clearBtn = document.getElementById('clearBtn');
        const adminActions = document.querySelector('.admin-actions');

        if (this.isAdmin) {
            // 管理员可见所有按钮
            if (adminActions) {
                adminActions.style.display = 'block';
            }
            if (exportBtn) exportBtn.style.display = 'inline-block';
            if (clearBtn) clearBtn.style.display = 'inline-block';

            // 显示管理员标识
            this.showAdminIndicator();
        } else {
            // 普通用户隐藏按钮
            if (adminActions) {
                adminActions.style.display = 'none';
            }
            if (exportBtn) exportBtn.style.display = 'none';
            if (clearBtn) clearBtn.style.display = 'none';

            // 隐藏管理员标识
            this.hideAdminIndicator();
        }
    }

    // 显示管理员标识
    showAdminIndicator() {
        let indicator = document.getElementById('adminIndicator');
        if (!indicator) {
            indicator = document.createElement('div');
            indicator.id = 'adminIndicator';
            indicator.className = 'admin-indicator';
            indicator.innerHTML = '🔧 管理员模式 <button onclick="window.partyDataManager.logoutAdmin()" style="margin-left: 10px; padding: 2px 6px; font-size: 12px;">注销</button>';
            indicator.title = '当前以管理员身份登录，可使用导出和清除功能';
            document.body.appendChild(indicator);
        }
        indicator.style.display = 'block';
    }

    // 隐藏管理员标识
    hideAdminIndicator() {
        const indicator = document.getElementById('adminIndicator');
        if (indicator) {
            indicator.style.display = 'none';
        }
    }

    // 导出数据功能
    async exportData() {
        if (!this.isAdmin) {
            if (!this.promptAdminPassword()) {
                return;
            }
        }

        try {
            console.log('开始导出数据...');
            // 这里调用原有的导出功能
            await this.exportSummaryData();
        } catch (error) {
            console.error('导出失败:', error);
            alert('导出失败: ' + error.message);
        }
    }

    // 清除当前单位数据功能
    async clearCurrentUnitData() {
        if (!this.isAdmin) {
            if (!this.promptAdminPassword()) {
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
            await this.clearUnitData(this.currentUnit);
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

        // 创建文件输入元素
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

    // 导入汇总数据
    async importSummaryData(file) {
        try {
            console.log('开始导入汇总数据...');

            // 显示进度
            this.showProgress('正在读取文件...', 20);

            // 读取Excel文件
            const data = await this.readExcelFile(file);

            this.showProgress('正在验证数据格式...', 40);

            // 验证数据格式
            if (!this.validateImportData(data)) {
                throw new Error('导入文件格式不正确，请确保包含正确的表头和数据');
            }

            this.showProgress('正在处理数据...', 60);

            // 处理导入的数据
            await this.processImportedData(data);

            this.showProgress('导入完成', 100);
            this.hideProgress();

            // 更新统计显示
            await this.updateStatistics();

            alert(`汇总数据导入成功！\n文件：${file.name}\n数据行数：${data.length - 1}`);

        } catch (error) {
            this.hideProgress();
            console.error('导入汇总数据失败:', error);
            alert('导入失败: ' + error.message);
        }
    }

    // 验证导入数据格式
    validateImportData(data) {
        if (!Array.isArray(data) || data.length < 2) {
            return false;
        }

        const headers = data[0];
        const expectedHeaders = ['单位', '党员人数', '党委数', '党总支数', '党支部数', '入党申请人数', '发展党员数', '转入党员数', '转出党员数', '死亡党员数'];

        // 检查表头是否匹配
        for (let i = 0; i < expectedHeaders.length; i++) {
            if (!headers[i] || headers[i].toString().trim() !== expectedHeaders[i]) {
                console.warn(`表头不匹配: 期望"${expectedHeaders[i]}", 实际"${headers[i]}"`);
                return false;
            }
        }

        return true;
    }

    // 处理导入的数据
    async processImportedData(data) {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readwrite');
            const store = transaction.objectStore('summaryData');

            // 清除所有现有数据
            const clearRequest = store.clear();

            clearRequest.onsuccess = () => {
                console.log('已清除现有汇总数据');

                // 处理导入的每一行数据
                const dataRows = data.slice(1); // 跳过表头
                let processedCount = 0;

                dataRows.forEach((row, index) => {
                    const unitName = row[0];
                    const partyMemberCount = parseInt(row[1]) || 0;
                    const committeeCount = parseInt(row[2]) || 0;
                    const branchCount = parseInt(row[3]) || 0;
                    const subBranchCount = parseInt(row[4]) || 0;
                    const applicantCount = parseInt(row[5]) || 0;
                    const developmentCount = parseInt(row[6]) || 0;
                    const transferInCount = parseInt(row[7]) || 0;
                    const transferOutCount = parseInt(row[8]) || 0;
                    const deathCount = parseInt(row[9]) || 0;

                    // 跳过总计行
                    if (unitName === '总计') {
                        processedCount++;
                        if (processedCount === dataRows.length) {
                            resolve();
                        }
                        return;
                    }

                    // 为每个数据类型创建记录
                    const records = [];

                    // 党员数据 (类型1)
                    for (let i = 0; i < partyMemberCount; i++) {
                        records.push({
                            unit: unitName,
                            type: '1',
                            rowIndex: i,
                            data: [unitName, unitName, `党员${i + 1}`, '', '', '', ''],
                            filename: '导入的汇总数据',
                            uploadTime: new Date().toISOString(),
                            processedTime: new Date().toISOString()
                        });
                    }

                    // 党组织数据 (类型2)
                    let orgIndex = 0;
                    for (let i = 0; i < committeeCount; i++) {
                        records.push({
                            unit: unitName,
                            type: '2',
                            rowIndex: orgIndex++,
                            data: [unitName, unitName, `党委${i + 1}`, '', '', '党委'],
                            filename: '导入的汇总数据',
                            uploadTime: new Date().toISOString(),
                            processedTime: new Date().toISOString()
                        });
                    }
                    for (let i = 0; i < branchCount; i++) {
                        records.push({
                            unit: unitName,
                            type: '2',
                            rowIndex: orgIndex++,
                            data: [unitName, unitName, `党总支${i + 1}`, '', '', '党总支'],
                            filename: '导入的汇总数据',
                            uploadTime: new Date().toISOString(),
                            processedTime: new Date().toISOString()
                        });
                    }
                    for (let i = 0; i < subBranchCount; i++) {
                        records.push({
                            unit: unitName,
                            type: '2',
                            rowIndex: orgIndex++,
                            data: [unitName, unitName, `党支部${i + 1}`, '', '', '党支部'],
                            filename: '导入的汇总数据',
                            uploadTime: new Date().toISOString(),
                            processedTime: new Date().toISOString()
                        });
                    }

                    // 申请人数据 (类型4)
                    for (let i = 0; i < applicantCount; i++) {
                        records.push({
                            unit: unitName,
                            type: '4',
                            rowIndex: i,
                            data: [unitName, unitName, `申请人${i + 1}`, '', ''],
                            filename: '导入的汇总数据',
                            uploadTime: new Date().toISOString(),
                            processedTime: new Date().toISOString()
                        });
                    }

                    // 其他类型数据...
                    // 这里可以根据需要添加更多类型的数据处理

                    // 批量添加记录
                    let addedCount = 0;
                    if (records.length === 0) {
                        processedCount++;
                        if (processedCount === dataRows.length) {
                            resolve();
                        }
                        return;
                    }

                    records.forEach(record => {
                        const addRequest = store.add(record);
                        addRequest.onsuccess = () => {
                            addedCount++;
                            if (addedCount === records.length) {
                                processedCount++;
                                if (processedCount === dataRows.length) {
                                    resolve();
                                }
                            }
                        };
                        addRequest.onerror = () => {
                            console.error('添加记录失败:', record);
                        };
                    });
                });

                if (dataRows.length === 0) {
                    resolve();
                }
            };

            clearRequest.onerror = () => {
                reject(new Error('清除现有数据失败'));
            };
        });
    }

    // 保存明细数据到IndexedDB
    async saveDetailData(type, data) {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readwrite');
            const store = transaction.objectStore('summaryData');

            // 先删除该单位该类型的旧数据
            const index = store.index('unit');
            const request = index.openCursor(IDBKeyRange.only(this.currentUnit));

            request.onsuccess = (event) => {
                const cursor = event.target.result;
                if (cursor) {
                    if (cursor.value.type === type) {
                        cursor.delete();
                    }
                    cursor.continue();
                } else {
                    // 添加新数据
                    const records = data.data.slice(1).map((row, index) => ({
                        unit: this.currentUnit,
                        type: type,
                        rowIndex: index,
                        data: row,
                        filename: data.filename,
                        uploadTime: data.uploadTime
                    }));

                    let completed = 0;
                    records.forEach(record => {
                        const addRequest = store.add(record);
                        addRequest.onsuccess = () => {
                            completed++;
                            if (completed === records.length) {
                                resolve();
                            }
                        };
                        addRequest.onerror = () => reject(addRequest.error);
                    });

                    if (records.length === 0) resolve();
                }
            };

            request.onerror = () => reject(request.error);
        });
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
                            <button onclick="window.partyDataManager.checkDatabaseStatus()" class="btn btn-secondary">检查数据库</button>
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
                            � 导输入管理员密码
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
                                �️ 导入汇总数据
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

            // 启用导出按钮
            const hasData = Object.keys(allUnitsStats).length > 0;
            const exportBtn = document.getElementById('exportBtn');
            if (exportBtn) {
                exportBtn.disabled = !hasData;
                exportBtn.textContent = hasData ? '导出汇总数据' : '暂无数据可导出';
            }

            console.log('✓ 统计信息更新完成');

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

    // 生成统计项目HTML
    generateStatsItems(stats) {
        const items = [
            { key: '1', label: '党员人数', icon: '👥' },
            { key: '2', label: '党组织数', icon: '🏛️' },
            { key: '4', label: '入党申请人数', icon: '📝' },
            { key: '5', label: '发展党员数', icon: '🌱' },
            { key: '6', label: '转入党员数', icon: '➡️' },
            { key: '7', label: '转出党员数', icon: '⬅️' },
            { key: '10', label: '死亡党员数', icon: '💐' }
        ];

        return items.map(item => `
            <div class="stat-item">
                <div class="stat-icon">${item.icon}</div>
                <div class="stat-content">
                    <div class="stat-label">${item.label}</div>
                    <div class="stat-value">${stats[item.key] || 0}</div>
                </div>
            </div>
        `).join('');
    }

    // 生成汇总表格HTML
    generateSummaryTable(allUnitsStats) {
        console.log('生成汇总表格，数据:', allUnitsStats);

        if (!allUnitsStats || Object.keys(allUnitsStats).length === 0) {
            return `
                <div class="no-data-message">
                    <p>📊 暂无统计数据</p>
                    <p><small>请先选择单位并上传明细数据，系统将自动生成统计报告</small></p>
                    <div class="upload-hint">
                        <p>💡 上传步骤：</p>
                        <ol>
                            <li>选择单位</li>
                            <li>上传基础数据（第二步）</li>
                            <li>上传明细数据（第三步）</li>
                            <li>查看统计结果（当前步骤）</li>
                        </ol>
                    </div>
                </div>
            `;
        }

        const headers = ['单位', '党员人数', '党委数', '党总支数', '党支部数', '入党申请人数', '发展党员数', '转入党员数', '转出党员数', '死亡党员数'];

        let tableHTML = `
            <table class="summary-data-table">
                <thead>
                    <tr>
                        ${headers.map(h => `<th>${h}</th>`).join('')}
                    </tr>
                </thead>
                <tbody>
        `;

        // 计算总计
        const totals = {
            '1': 0, '2_委': 0, '2_总支': 0, '2_支部': 0,
            '4': 0, '5': 0, '6': 0, '7': 0, '10': 0
        };

        // 添加各单位数据行
        Object.entries(allUnitsStats).forEach(([unit, stats]) => {
            const orgStats = this.analyzeOrganizationTypes(stats['2'] || []);

            tableHTML += `
                <tr>
                    <td>${unit}</td>
                    <td>${stats['1'] || 0}</td>
                    <td>${orgStats.党委 || 0}</td>
                    <td>${orgStats.党总支 || 0}</td>
                    <td>${orgStats.党支部 || 0}</td>
                    <td>${stats['4'] || 0}</td>
                    <td>${stats['5'] || 0}</td>
                    <td>${stats['6'] || 0}</td>
                    <td>${stats['7'] || 0}</td>
                    <td>${stats['10'] || 0}</td>
                </tr>
            `;

            // 累计总数
            totals['1'] += stats['1'] || 0;
            totals['2_委'] += orgStats.党委 || 0;
            totals['2_总支'] += orgStats.党总支 || 0;
            totals['2_支部'] += orgStats.党支部 || 0;
            totals['4'] += stats['4'] || 0;
            totals['5'] += stats['5'] || 0;
            totals['6'] += stats['6'] || 0;
            totals['7'] += stats['7'] || 0;
            totals['10'] += stats['10'] || 0;
        });

        // 添加总计行
        tableHTML += `
                    <tr class="total-row">
                        <td><strong>总计</strong></td>
                        <td><strong>${totals['1']}</strong></td>
                        <td><strong>${totals['2_委']}</strong></td>
                        <td><strong>${totals['2_总支']}</strong></td>
                        <td><strong>${totals['2_支部']}</strong></td>
                        <td><strong>${totals['4']}</strong></td>
                        <td><strong>${totals['5']}</strong></td>
                        <td><strong>${totals['6']}</strong></td>
                        <td><strong>${totals['7']}</strong></td>
                        <td><strong>${totals['10']}</strong></td>
                    </tr>
                </tbody>
            </table>
        `;

        return tableHTML;
    }

    // 分析党组织类型
    analyzeOrganizationTypes(orgData) {
        const types = { 党委: 0, 党总支: 0, 党支部: 0 };

        console.log('分析党组织类型，输入数据:', orgData);

        if (Array.isArray(orgData)) {
            orgData.forEach((record, index) => {
                console.log(`党组织记录 ${index}:`, record);

                // 获取D列（组织类别）的数据
                // 注意：由于数据存储时前面添加了单位信息，原始D列现在是索引5
                // enhancedRow = [currentUnit, unitFullName, A, B, C, D, ...]
                // 所以原始D列（组织类别）现在是索引5
                let orgCategory = '';
                if (record && record.data && Array.isArray(record.data) && record.data[5]) {
                    orgCategory = String(record.data[5]).trim();
                }

                console.log(`组织类别 (D列): "${orgCategory}"`);

                if (orgCategory && typeof orgCategory === 'string') {
                    // 使用正则表达式进行分类
                    // 1. 包含"党委"的归为党委类
                    if (/党委/.test(orgCategory)) {
                        types.党委++;
                        console.log('识别为党委:', orgCategory);
                    }
                    // 2. 包含"总"的归为党总支类（党总支、党总支部、党总支部委员会等）
                    else if (/总/.test(orgCategory)) {
                        types.党总支++;
                        console.log('识别为党总支:', orgCategory);
                    }
                    // 3. 其他命名归为党支部类（党支部、联合党支部、党支部委员会等）
                    else {
                        types.党支部++;
                        console.log('识别为党支部:', orgCategory);
                    }
                } else {
                    console.log('无效的组织类别:', orgCategory, typeof orgCategory);
                    // 如果D列为空，尝试从A列（组织名称）获取信息作为备用
                    // 原始A列现在是索引2
                    let orgName = '';
                    if (record && record.data && Array.isArray(record.data) && record.data[2]) {
                        orgName = String(record.data[2]).trim();
                        console.log(`备用分析 - 组织名称 (原始A列): "${orgName}"`);

                        if (/党委/.test(orgName)) {
                            types.党委++;
                            console.log('备用识别为党委:', orgName);
                        } else if (/总/.test(orgName)) {
                            types.党总支++;
                            console.log('备用识别为党总支:', orgName);
                        } else if (/党支部|支部/.test(orgName)) {
                            types.党支部++;
                            console.log('备用识别为党支部:', orgName);
                        } else {
                            console.log('无法识别的组织类型:', orgName);
                        }
                    }
                }
            });
        } else {
            console.log('orgData 不是数组:', typeof orgData, orgData);
        }

        console.log('党组织类型分析结果:', types);
        return types;
    }

    // 获取所有单位的统计数据
    async getAllUnitsStatistics() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readonly');
            const store = transaction.objectStore('summaryData');
            const request = store.getAll();

            request.onsuccess = () => {
                const allRecords = request.result;
                const unitStats = {};

                allRecords.forEach(record => {
                    const unit = record.unit;
                    const type = record.type;

                    if (!unitStats[unit]) {
                        unitStats[unit] = {};
                    }

                    if (!unitStats[unit][type]) {
                        unitStats[unit][type] = [];
                    }

                    unitStats[unit][type].push(record);
                });

                // 转换为计数格式，但保留原始数据用于分析
                const result = {};
                Object.entries(unitStats).forEach(([unit, types]) => {
                    result[unit] = {};
                    Object.entries(types).forEach(([type, records]) => {
                        if (type === '2') {
                            // 对于党组织数据，保留原始记录用于类型分析
                            result[unit][type] = records;
                        } else {
                            result[unit][type] = records.length;
                        }
                    });
                });

                resolve(result);
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 获取单位统计信息
    async getUnitStatistics() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readonly');
            const store = transaction.objectStore('summaryData');
            const index = store.index('unit');
            const request = index.openCursor(IDBKeyRange.only(this.currentUnit));

            const stats = {};

            request.onsuccess = (event) => {
                const cursor = event.target.result;
                if (cursor) {
                    const type = cursor.value.type;
                    stats[type] = (stats[type] || 0) + 1;
                    cursor.continue();
                } else {
                    resolve(stats);
                }
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 获取类型标签
    getTypeLabel(type) {
        const labels = {
            '1': '党员花名册',
            '2': '党组织名单',
            '4': '入党申请人名册',
            '5': '发展党员名册',
            '6': '转入党员名册',
            '7': '转出党员名册',
            '10': '死亡党员名册'
        };
        return labels[type] || `类型${type}`;
    }

    // 导出汇总数据
    async exportSummaryData() {
        try {
            this.showProgress('正在准备导出数据...', 20);

            const allUnitsStats = await this.getAllUnitsStatistics();

            this.showProgress('正在生成Excel文件...', 60);

            const workbook = XLSX.utils.book_new();

            // 创建汇总统计表（第一个工作表）
            const summaryTableData = this.generateSummaryTableForExport(allUnitsStats);
            const summarySheet = XLSX.utils.aoa_to_sheet(summaryTableData);
            XLSX.utils.book_append_sheet(workbook, summarySheet, '汇总统计表');

            // 为每种类型创建详细数据工作表
            const allDetailData = await this.getAllDetailData();
            Object.entries(allDetailData).forEach(([type, records]) => {
                if (records.length > 0) {
                    const sheetData = [
                        ['序号', '单位简称', '单位全称', '文件名', '上传时间', ...this.getExportHeaders(type)],
                        ...records.map((record, index) => [
                            index + 1,
                            record.unit,
                            record.unitFullName || this.getUnitFullName(record.unit),
                            record.filename,
                            new Date(record.uploadTime).toLocaleString(),
                            ...(record.originalData || record.data)
                        ])
                    ];

                    const worksheet = XLSX.utils.aoa_to_sheet(sheetData);
                    XLSX.utils.book_append_sheet(workbook, worksheet, this.getTypeLabel(type));
                }
            });

            this.showProgress('正在下载文件...', 90);

            // 导出文件
            const fileName = `所有单位党员数据汇总_${new Date().toISOString().split('T')[0]}.xlsx`;
            XLSX.writeFile(workbook, fileName);

            this.showProgress('导出完成', 100);
            this.hideProgress();

            this.showSuccess('数据导出成功！');

        } catch (error) {
            this.hideProgress();
            this.showError('导出失败: ' + error.message);
        }
    }

    // 生成用于导出的汇总表格数据
    generateSummaryTableForExport(allUnitsStats) {
        const headers = ['单位', '党员人数', '党委数', '党总支数', '党支部数', '入党申请人数', '发展党员数', '转入党员数', '转出党员数', '死亡党员数'];
        const data = [headers];

        // 计算总计
        const totals = {
            '1': 0, '2_委': 0, '2_总支': 0, '2_支部': 0,
            '4': 0, '5': 0, '6': 0, '7': 0, '10': 0
        };

        // 添加各单位数据行
        Object.entries(allUnitsStats).forEach(([unit, stats]) => {
            const orgStats = this.analyzeOrganizationTypes(stats['2'] || []);

            data.push([
                unit,
                stats['1'] || 0,
                orgStats.党委 || 0,
                orgStats.党总支 || 0,
                orgStats.党支部 || 0,
                stats['4'] || 0,
                stats['5'] || 0,
                stats['6'] || 0,
                stats['7'] || 0,
                stats['10'] || 0
            ]);

            // 累计总数
            totals['1'] += stats['1'] || 0;
            totals['2_委'] += orgStats.党委 || 0;
            totals['2_总支'] += orgStats.党总支 || 0;
            totals['2_支部'] += orgStats.党支部 || 0;
            totals['4'] += stats['4'] || 0;
            totals['5'] += stats['5'] || 0;
            totals['6'] += stats['6'] || 0;
            totals['7'] += stats['7'] || 0;
            totals['10'] += stats['10'] || 0;
        });

        // 添加总计行
        data.push([
            '总计',
            totals['1'],
            totals['2_委'],
            totals['2_总支'],
            totals['2_支部'],
            totals['4'],
            totals['5'],
            totals['6'],
            totals['7'],
            totals['10']
        ]);

        return data;
    }

    // 获取所有详细数据
    async getAllDetailData() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readonly');
            const store = transaction.objectStore('summaryData');
            const request = store.getAll();

            request.onsuccess = () => {
                const allRecords = request.result;
                const typeData = {};

                allRecords.forEach(record => {
                    const type = record.type;
                    if (!typeData[type]) {
                        typeData[type] = [];
                    }
                    typeData[type].push(record);
                });

                resolve(typeData);
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 获取所有单位数据
    async getAllUnitData() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readonly');
            const store = transaction.objectStore('summaryData');
            const index = store.index('unit');
            const request = index.openCursor(IDBKeyRange.only(this.currentUnit));

            const allData = {};

            request.onsuccess = (event) => {
                const cursor = event.target.result;
                if (cursor) {
                    const record = cursor.value;
                    if (!allData[record.type]) {
                        allData[record.type] = [];
                    }
                    allData[record.type].push(record);
                    cursor.continue();
                } else {
                    resolve(allData);
                }
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 获取导出表头
    getExportHeaders(type) {
        // 这里可以根据不同类型返回不同的表头
        // 暂时返回通用表头
        return ['姓名', '身份证号', '性别', '出生日期', '其他信息'];
    }

    // 清除单位数据
    async clearUnitData() {
        if (!this.currentUnit) return;

        if (!confirm(`确定要清除 ${this.currentUnit} 的所有数据吗？此操作不可恢复！`)) {
            return;
        }

        try {
            this.showProgress('正在清除数据...', 50);

            await this.clearUnitFromDB();

            // 重置界面状态
            this.localData = null;
            this.nationalData = null;
            this.detailData = {};

            document.getElementById('localDataStatus').textContent = '';
            document.getElementById('nationalDataStatus').textContent = '';
            document.getElementById('compareResult').className = 'result-area';

            document.querySelectorAll('.detail-status').forEach(status => {
                status.textContent = '';
            });

            document.querySelectorAll('.detail-file').forEach(input => {
                input.value = '';
            });

            this.updateStatistics();
            this.updateCompareButton();

            this.showProgress('清除完成', 100);
            this.hideProgress();

            this.showSuccess('数据清除成功！');

        } catch (error) {
            this.hideProgress();
            this.showError('清除失败: ' + error.message);
        }
    }

    // 从数据库清除单位数据
    async clearUnitFromDB() {
        return new Promise((resolve, reject) => {
            const transaction = this.db.transaction(['summaryData'], 'readwrite');
            const store = transaction.objectStore('summaryData');
            const index = store.index('unit');
            const request = index.openCursor(IDBKeyRange.only(this.currentUnit));

            request.onsuccess = (event) => {
                const cursor = event.target.result;
                if (cursor) {
                    cursor.delete();
                    cursor.continue();
                } else {
                    resolve();
                }
            };

            request.onerror = () => reject(request.error);
        });
    }

    // 显示进度
    showProgress(text, percent) {
        const modal = document.getElementById('progressModal');
        const fill = document.getElementById('progressFill');
        const textEl = document.getElementById('progressText');

        modal.style.display = 'flex';
        fill.style.width = percent + '%';
        textEl.textContent = text;
    }

    // 隐藏进度
    hideProgress() {
        setTimeout(() => {
            document.getElementById('progressModal').style.display = 'none';
        }, 500);
    }

    // 显示成功消息
    showSuccess(message) {
        // 可以实现一个toast提示
        alert(message);
    }

    // 显示错误消息
    showError(message) {
        alert('错误: ' + message);
    }

    // 更新UI状态
    updateUI() {
        const detailSection = document.querySelector('.detail-data-upload');
        if (this.currentUnit) {
            detailSection.style.opacity = '0.5';
            detailSection.style.pointerEvents = 'none';
        }
        this.updateCompareButton();
    }

    // 调试函数
    debugStatus() {
        console.log('=== 系统状态调试 ===');
        console.log('当前单位:', this.currentUnit);
        console.log('单机数据:', this.localData ? `${this.localData.length}行` : '未上传');
        console.log('全国数据:', this.nationalData ? `${this.nationalData.length}行` : '未上传');

        if (this.localData) {
            console.log('单机数据表头:', this.localData[0]);
        }
        if (this.nationalData) {
            console.log('全国数据表头:', this.nationalData[0]);
        }

        const btn = document.getElementById('compareBtn');
        console.log('比对按钮状态:', btn.disabled ? '禁用' : '启用');
        console.log('==================');
    }

    // 加载单位数据
    async loadUnitData() {
        if (!this.currentUnit) return;
        await this.updateStatistics();
    }

    // 加载存储的数据
    loadStoredData() {
        // 页面加载时恢复之前的状态
        this.updateStatistics();
    }

    // 导出比对结果
    async exportCompareResults() {
        if (!this.compareResults) {
            this.showError('没有比对结果可以导出');
            return;
        }

        try {
            this.showProgress('正在生成比对结果文件...', 20);

            const workbook = XLSX.utils.book_new();
            const results = this.compareResults;

            // 1. 单机库数据（处理后的）
            if (results.localOnly.length > 0 || results.matched > 0) {
                const localData = [
                    ['序号', '姓名', '身份证号', '性别', '民族', '出生日期', '学历', '入党时间', '个人身份', '人员类别', '年龄', '党龄']
                ];

                let index = 1;
                // 添加匹配的记录
                results.differences.forEach(diff => {
                    const row = diff.localRow;
                    localData.push([
                        index++,
                        row.姓名 || '',
                        diff.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                // 添加仅单机存在的记录
                results.localOnly.forEach(item => {
                    const row = item.processedRow;
                    localData.push([
                        index++,
                        row.姓名 || '',
                        item.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                const localSheet = XLSX.utils.aoa_to_sheet(localData);
                XLSX.utils.book_append_sheet(workbook, localSheet, '单机');
            }

            this.showProgress('生成全国库数据...', 40);

            // 2. 全国库数据（处理后的）
            if (results.nationalOnly.length > 0 || results.matched > 0) {
                const nationalData = [
                    ['序号', '姓名', '身份证号码', '性别', '民族', '出生日期', '学历', '入党日期', '工作岗位', '人员类别', '年龄', '党龄']
                ];

                let index = 1;
                // 添加匹配的记录
                results.differences.forEach(diff => {
                    const row = diff.nationalRow;
                    nationalData.push([
                        index++,
                        row.姓名 || '',
                        diff.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                // 添加仅全国存在的记录
                results.nationalOnly.forEach(item => {
                    const row = item.processedRow;
                    nationalData.push([
                        index++,
                        row.姓名 || '',
                        item.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                const nationalSheet = XLSX.utils.aoa_to_sheet(nationalData);
                XLSX.utils.book_append_sheet(workbook, nationalSheet, '全国');
            }

            this.showProgress('生成差异数据...', 60);

            // 3. 单机多的人
            if (results.localOnly.length > 0) {
                const localOnlyData = [
                    ['序号', '姓名', '身份证号', '性别', '民族', '出生日期', '学历', '入党时间', '个人身份', '人员类别', '年龄', '党龄']
                ];

                results.localOnly.forEach((item, index) => {
                    const row = item.processedRow;
                    localOnlyData.push([
                        index + 1,
                        row.姓名 || '',
                        item.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                const localOnlySheet = XLSX.utils.aoa_to_sheet(localOnlyData);
                XLSX.utils.book_append_sheet(workbook, localOnlySheet, '单机多');
            }

            // 4. 单机少的人
            if (results.nationalOnly.length > 0) {
                const nationalOnlyData = [
                    ['序号', '姓名', '身份证号码', '性别', '民族', '出生日期', '学历', '入党日期', '工作岗位', '人员类别', '年龄', '党龄']
                ];

                results.nationalOnly.forEach((item, index) => {
                    const row = item.processedRow;
                    nationalOnlyData.push([
                        index + 1,
                        row.姓名 || '',
                        item.idCard,
                        row.性别 || '',
                        row.民族 || '',
                        row.出生日期 || '',
                        row.学历 || '',
                        row.入党时间 || '',
                        row.个人身份 || '',
                        row.人员类别 || '',
                        row.年龄 || '',
                        row.党龄 || ''
                    ]);
                });

                const nationalOnlySheet = XLSX.utils.aoa_to_sheet(nationalOnlyData);
                XLSX.utils.book_append_sheet(workbook, nationalOnlySheet, '单机少');
            }

            this.showProgress('生成字段差异数据...', 80);

            // 5. 各字段差异
            Object.entries(results.detailedDifferences).forEach(([field, diffs]) => {
                if (diffs.length > 0) {
                    const diffData = [
                        ['姓名', '身份证号', '单机表信息', '全国表信息']
                    ];

                    diffs.forEach(diff => {
                        diffData.push([
                            diff.姓名,
                            diff.身份证号,
                            diff.单机表信息,
                            diff.全国表信息
                        ]);
                    });

                    const diffSheet = XLSX.utils.aoa_to_sheet(diffData);
                    XLSX.utils.book_append_sheet(workbook, diffSheet, `${field}差异`);
                }
            });

            this.showProgress('正在下载文件...', 95);

            // 导出文件
            const fileName = `${this.currentUnit}_数据比对结果_${new Date().toISOString().split('T')[0]}.xlsx`;
            XLSX.writeFile(workbook, fileName);

            this.showProgress('导出完成', 100);
            this.hideProgress();

            this.showSuccess('比对结果导出成功！');

        } catch (error) {
            this.hideProgress();
            this.showError('导出失败: ' + error.message);
        }
    }

    // 保存比对结果
    async saveCompareResults(results) {
        // 将比对结果保存到IndexedDB中，供后续使用
        try {
            const transaction = this.db.transaction(['units'], 'readwrite');
            const store = transaction.objectStore('units');

            const unitData = {
                name: this.currentUnit,
                compareResults: results,
                compareTime: new Date().toISOString(),
                localDataCount: (results.localOnly.length + results.matched),
                nationalDataCount: (results.nationalOnly.length + results.matched),
                differenceCount: results.differences.length
            };

            await new Promise((resolve, reject) => {
                const request = store.put(unitData);
                request.onsuccess = () => resolve();
                request.onerror = () => reject(request.error);
            });

        } catch (error) {
            console.error('保存比对结果失败:', error);
        }
    }
}

// 初始化应用
document.addEventListener('DOMContentLoaded', () => {
    console.log('页面加载完成，初始化党员数据管理系统...');
    const manager = new PartyDataManager();

    // 添加全局调试函数
    window.debugPartySystem = () => manager.debugStatus();

    console.log('系统初始化完成');
});