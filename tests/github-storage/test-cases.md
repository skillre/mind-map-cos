# GitHub存储功能测试案例

## 测试案例概述

本文档包含GitHub存储功能的核心接口测试案例，覆盖5个主要功能需求（FR-001至FR-005）。每个测试案例都基于bash脚本实现，遵循项目的测试机制规范。

---

## 测试案例1：GitHub存储配置测试 (FR-001)

### 测试目标
验证GitHub仓库连接参数配置和验证功能的正确性。

### 测试前置条件
- GitHub Personal Access Token已配置
- 测试仓库已创建并具有读写权限
- 测试服务已启动

### 测试步骤

```bash
#!/bin/bash
# 测试GitHub存储配置功能

test_github_config() {
    log_info "开始GitHub存储配置测试"
    
    # 1. 测试配置保存功能
    local config_data='{
        "owner": "'"$GITHUB_TEST_OWNER"'",
        "repo": "'"$GITHUB_TEST_REPO"'",
        "token": "'"$GITHUB_TEST_TOKEN"'",
        "branch": "'"$GITHUB_TEST_BRANCH"'",
        "path": "'"$GITHUB_TEST_PATH"'"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/config" "$config_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "配置保存请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "配置保存失败: $response"
        return 1
    fi
    
    # 2. 测试配置获取功能
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/config")
    
    if [[ $? -ne 0 ]]; then
        log_error "配置获取请求失败"
        return 1
    fi
    
    local owner repo branch path
    owner=$(echo "$response" | jq -r '.data.owner // empty')
    repo=$(echo "$response" | jq -r '.data.repo // empty')
    branch=$(echo "$response" | jq -r '.data.branch // empty')
    path=$(echo "$response" | jq -r '.data.path // empty')
    
    if [[ -z "$owner" || -z "$repo" || -z "$branch" || -z "$path" ]]; then
        log_error "配置获取失败，数据不完整"
        return 1
    fi
    
    # 3. 测试配置验证功能
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/config/validate" "$config_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "配置验证请求失败"
        return 1
    fi
    
    local valid
    valid=$(echo "$response" | jq -r '.data.valid // false')
    
    if [[ "$valid" != "true" ]]; then
        log_error "配置验证失败"
        return 1
    fi
    
    log_success "GitHub存储配置测试通过"
    return 0
}
```

### 预期结果
- 配置保存成功，返回success: true
- 配置获取成功，返回完整的配置信息
- 配置验证成功，返回valid: true

---

## 测试案例2：文件管理测试 (FR-002)

### 测试目标
验证GitHub仓库中思维导图文件的增删改查操作功能。

### 测试前置条件
- GitHub存储配置已完成
- 测试仓库具有文件操作权限
- 测试文件内容已准备

### 测试步骤

```bash
#!/bin/bash
# 测试文件管理功能

test_file_management() {
    log_info "开始文件管理测试"
    
    # 1. 测试文件创建功能
    local test_filename="test_mind_map_$(date +%s).smm"
    local test_content='{"root":{"data":{"text":"测试根节点"},"children":[{"data":{"text":"子节点1"}},{"data":{"text":"子节点2"}}]}}'
    
    local file_data='{
        "filename": "'"$test_filename"'",
        "content": '"$(echo "$test_content" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/files/save" "$file_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "文件创建请求失败"
        return 1
    fi
    
    local sha
    sha=$(echo "$response" | jq -r '.data.sha // empty')
    
    if [[ -z "$sha" ]]; then
        log_error "文件创建失败，未返回SHA"
        return 1
    fi
    
    # 2. 测试文件列表获取功能
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/files")
    
    if [[ $? -ne 0 ]]; then
        log_error "文件列表获取请求失败"
        return 1
    fi
    
    local is_array
    is_array=$(echo "$response" | jq 'if type == "array" then true else false end')
    
    if [[ "$is_array" != "true" ]]; then
        log_error "文件列表响应格式错误"
        return 1
    fi
    
    # 3. 测试文件读取功能
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/files/read?filename=$test_filename")
    
    if [[ $? -ne 0 ]]; then
        log_error "文件读取请求失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    
    if [[ -z "$content" ]]; then
        log_error "文件读取失败，未返回内容"
        return 1
    fi
    
    # 4. 测试文件更新功能
    local updated_content='{"root":{"data":{"text":"更新后的根节点"},"children":[{"data":{"text":"更新的子节点1"}},{"data":{"text":"更新的子节点2"}}]}}'
    
    local update_data='{
        "filename": "'"$test_filename"'",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"',
        "message": "更新测试文件"
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/files/save" "$update_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "文件更新请求失败"
        return 1
    fi
    
    # 5. 测试文件删除功能
    local list_response
    list_response=$(http_request "GET" "$TEST_API_BASE_URL/github/files")
    
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "$test_filename" '.[] | select(.name == $filename)')
    
    local file_sha
    file_sha=$(echo "$file_info" | jq -r '.sha')
    
    local delete_data='{
        "path": "'"$GITHUB_TEST_PATH/$test_filename"'",
        "sha": "'"$file_sha"'"
    }'
    
    response=$(http_request "DELETE" "$TEST_API_BASE_URL/github/files/delete" "$delete_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "文件删除请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "文件删除失败"
        return 1
    fi
    
    log_success "文件管理测试通过"
    return 0
}
```

### 预期结果
- 文件创建成功，返回有效的SHA值
- 文件列表获取成功，返回数组格式
- 文件读取成功，返回正确的文件内容
- 文件更新成功，内容正确更新
- 文件删除成功，返回success: true

---

## 测试案例3：实时保存功能测试 (FR-003)

### 测试目标
验证思维导图数据变化时的自动保存功能。

### 测试前置条件
- GitHub存储配置已完成
- 文件管理功能正常
- 自动保存功能已启用

### 测试步骤

```bash
#!/bin/bash
# 测试实时保存功能

test_auto_save() {
    log_info "开始实时保存功能测试"
    
    # 1. 启用自动保存功能
    local auto_save_config='{
        "enabled": true,
        "interval": 5,
        "enabled": true
    }'
    
    local response
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/auto-save/config" "$auto_save_config")
    
    if [[ $? -ne 0 ]]; then
        log_error "自动保存配置请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "自动保存配置失败"
        return 1
    fi
    
    # 2. 创建测试文件
    local test_filename="auto_save_test_$(date +%s).smm"
    local initial_content='{"root":{"data":{"text":"自动保存测试"},"children":[]}}'
    
    local file_data='{
        "filename": "'"$test_filename"'",
        "content": '"$(echo "$initial_content" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/files/save" "$file_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "测试文件创建失败"
        return 1
    fi
    
    # 3. 模拟数据变化并触发自动保存
    local updated_content='{"root":{"data":{"text":"自动保存测试-已更新"},"children":[{"data":{"text":"新增节点"}}]}}'
    
    local update_data='{
        "filename": "'"$test_filename"'",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"'
    }'
    
    # 发送数据变化通知
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/auto-save/trigger" "$update_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "自动保存触发请求失败"
        return 1
    fi
    
    # 4. 等待自动保存完成
    sleep 7
    
    # 5. 验证自动保存结果
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/files/read?filename=$test_filename")
    
    if [[ $? -ne 0 ]]; then
        log_error "自动保存后文件读取失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    local actual_text
    actual_text=$(echo "$content" | jq -r '.root.data.text')
    
    if [[ "$actual_text" != "自动保存测试-已更新" ]]; then
        log_error "自动保存失败，内容未正确更新"
        return 1
    fi
    
    # 6. 测试自动保存状态获取
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/auto-save/status")
    
    if [[ $? -ne 0 ]]; then
        log_error "自动保存状态获取失败"
        return 1
    fi
    
    local enabled
    enabled=$(echo "$response" | jq -r '.data.enabled // false')
    local last_save
    last_save=$(echo "$response" | jq -r '.data.lastSave // empty')
    
    if [[ "$enabled" != "true" || -z "$last_save" ]]; then
        log_error "自动保存状态获取失败"
        return 1
    fi
    
    # 7. 清理测试文件
    local list_response
    list_response=$(http_request "GET" "$TEST_API_BASE_URL/github/files")
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "$test_filename" '.[] | select(.name == $filename)')
    local file_sha
    file_sha=$(echo "$file_info" | jq -r '.sha')
    
    local delete_data='{
        "path": "'"$GITHUB_TEST_PATH/$test_filename"'",
        "sha": "'"$file_sha"'"
    }'
    
    http_request "DELETE" "$TEST_API_BASE_URL/github/files/delete" "$delete_data" > /dev/null 2>&1
    
    log_success "实时保存功能测试通过"
    return 0
}
```

### 预期结果
- 自动保存配置成功启用
- 数据变化触发自动保存
- 自动保存完成后内容正确更新
- 自动保存状态获取成功

---

## 测试案例4：工具栏集成测试 (FR-004)

### 测试目标
验证工具栏GitHub按钮和功能菜单的集成。

### 测试前置条件
- GitHub存储配置已完成
- 前端界面已加载
- 工具栏组件已渲染

### 测试步骤

```bash
#!/bin/bash
# 测试工具栏集成功能

test_toolbar_integration() {
    log_info "开始工具栏集成测试"
    
    # 1. 测试工具栏GitHub按钮状态
    local response
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/toolbar/status")
    
    if [[ $? -ne 0 ]]; then
        log_error "工具栏状态获取请求失败"
        return 1
    fi
    
    local button_visible
    button_visible=$(echo "$response" | jq -r '.data.buttonVisible // false')
    local connection_status
    connection_status=$(echo "$response" | jq -r '.data.connectionStatus // empty')
    
    if [[ "$button_visible" != "true" || -z "$connection_status" ]]; then
        log_error "工具栏GitHub按钮状态获取失败"
        return 1
    fi
    
    # 2. 测试工具栏菜单功能
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/toolbar/menu")
    
    if [[ $? -ne 0 ]]; then
        log_error "工具栏菜单获取请求失败"
        return 1
    fi
    
    local menu_items
    menu_items=$(echo "$response" | jq -r '.data.menuItems // empty')
    
    if [[ -z "$menu_items" ]]; then
        log_error "工具栏菜单项获取失败"
        return 1
    fi
    
    # 3. 验证菜单项包含必要功能
    local has_config has_file_management has_auto_save
    has_config=$(echo "$menu_items" | jq 'any(.id == "config")')
    has_file_management=$(echo "$menu_items" | jq 'any(.id == "file-management")')
    has_auto_save=$(echo "$menu_items" | jq 'any(.id == "auto-save")')
    
    if [[ "$has_config" != "true" || "$has_file_management" != "true" || "$has_auto_save" != "true" ]]; then
        log_error "工具栏菜单缺少必要功能项"
        return 1
    fi
    
    # 4. 测试工具栏按钮点击事件
    local click_data='{
        "buttonId": "github",
        "action": "click"
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/toolbar/click" "$click_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "工具栏按钮点击事件失败"
        return 1
    fi
    
    local menu_shown
    menu_shown=$(echo "$response" | jq -r '.data.menuShown // false')
    
    if [[ "$menu_shown" != "true" ]]; then
        log_error "工具栏按钮点击后菜单未显示"
        return 1
    fi
    
    # 5. 测试工具栏连接状态更新
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/toolbar/update-status" '{"connected": true}')
    
    if [[ $? -ne 0 ]]; then
        log_error "工具栏连接状态更新失败"
        return 1
    fi
    
    local updated_status
    updated_status=$(echo "$response" | jq -r '.data.connectionStatus // empty')
    
    if [[ "$updated_status" != "connected" ]]; then
        log_error "工具栏连接状态更新失败"
        return 1
    fi
    
    log_success "工具栏集成测试通过"
    return 0
}
```

### 预期结果
- 工具栏GitHub按钮可见且状态正确
- 工具栏菜单包含配置、文件管理、自动保存功能
- 工具栏按钮点击事件正常响应
- 工具栏连接状态更新正常

---

## 测试案例5：存储模式切换测试 (FR-005)

### 测试目标
验证本地存储和GitHub存储模式之间的切换功能。

### 测试前置条件
- GitHub存储配置已完成
- 本地存储功能正常
- 当前有编辑中的思维导图数据

### 测试步骤

```bash
#!/bin/bash
# 测试存储模式切换功能

test_storage_mode_switch() {
    log_info "开始存储模式切换测试"
    
    # 1. 获取当前存储模式
    local response
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/storage/mode")
    
    if [[ $? -ne 0 ]]; then
        log_error "存储模式获取请求失败"
        return 1
    fi
    
    local current_mode
    current_mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ -z "$current_mode" ]]; then
        log_error "当前存储模式获取失败"
        return 1
    fi
    
    # 2. 创建测试数据
    local test_content='{"root":{"data":{"text":"存储模式切换测试"},"children":[{"data":{"text":"测试节点"}}]}}'
    
    local save_data='{
        "content": '"$(echo "$test_content" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/storage/save-current" "$save_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "当前数据保存失败"
        return 1
    fi
    
    # 3. 切换到GitHub存储模式
    local switch_data='{
        "mode": "github",
        "saveCurrent": true
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/storage/switch" "$switch_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "存储模式切换请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "存储模式切换失败"
        return 1
    fi
    
    # 4. 验证切换后的模式
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/storage/mode")
    
    if [[ $? -ne 0 ]]; then
        log_error "切换后存储模式获取失败"
        return 1
    fi
    
    local new_mode
    new_mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$new_mode" != "github" ]]; then
        log_error "存储模式切换验证失败"
        return 1
    fi
    
    # 5. 验证数据在GitHub存储中
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/storage/current-data")
    
    if [[ $? -ne 0 ]]; then
        log_error "GitHub存储数据获取失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    
    if [[ -z "$content" ]]; then
        log_error "GitHub存储中未找到数据"
        return 1
    fi
    
    # 6. 切换回本地存储模式
    switch_data='{
        "mode": "local",
        "saveCurrent": true
    }'
    
    response=$(http_request "POST" "$TEST_API_BASE_URL/github/storage/switch" "$switch_data")
    
    if [[ $? -ne 0 ]]; then
        log_error "切换回本地存储失败"
        return 1
    fi
    
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "切换回本地存储失败"
        return 1
    fi
    
    # 7. 验证切换回本地存储
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/storage/mode")
    
    if [[ $? -ne 0 ]]; then
        log_error "本地存储模式验证失败"
        return 1
    fi
    
    local final_mode
    final_mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$final_mode" != "local" ]]; then
        log_error "本地存储模式验证失败"
        return 1
    fi
    
    # 8. 验证数据在本地存储中
    response=$(http_request "GET" "$TEST_API_BASE_URL/github/storage/current-data")
    
    if [[ $? -ne 0 ]]; then
        log_error "本地存储数据获取失败"
        return 1
    fi
    
    content=$(echo "$response" | jq -r '.data.content // empty')
    
    if [[ -z "$content" ]]; then
        log_error "本地存储中未找到数据"
        return 1
    fi
    
    log_success "存储模式切换测试通过"
    return 0
}
```

### 预期结果
- 存储模式切换成功
- 切换时当前数据自动保存
- 切换后数据在对应存储中可访问
- 模式状态正确更新

---

## 测试执行说明

### 运行单个测试案例
```bash
# 运行GitHub存储配置测试
bash tests/github-storage/run-tests.sh config

# 运行文件管理测试
bash tests/github-storage/run-tests.sh file

# 运行实时保存功能测试
bash tests/github-storage/run-tests.sh autosave

# 运行工具栏集成测试
bash tests/github-storage/run-tests.sh toolbar

# 运行存储模式切换测试
bash tests/github-storage/run-tests.sh storage
```

### 运行所有测试案例
```bash
# 运行所有GitHub存储功能测试
bash tests/github-storage/run-tests.sh
```

### 测试结果验证
每个测试案例都会返回详细的执行结果，包括：
- 测试用例执行状态（通过/失败）
- 错误信息和调试日志
- API响应数据验证
- 功能完整性检查

测试结果将自动记录到日志文件中，便于后续分析和问题排查。