#!/bin/bash

# GitHub存储模式切换测试用例 (FR-005)
# 测试本地和GitHub存储模式切换功能

# 加载测试工具函数
source "$(dirname "$0")/test-utils.sh"

# 测试存储模式获取
test_get_storage_mode() {
    log_info "测试存储模式获取"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/mode")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "存储模式获取请求失败"
        return 1
    fi
    
    local mode
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    local supported_modes
    supported_modes=$(echo "$response" | jq -r '.data.supportedModes // empty')
    
    if [[ -z "$mode" || -z "$supported_modes" ]]; then
        log_error "存储模式获取失败，数据不完整: $response"
        return 1
    fi
    
    # 验证支持的存储模式
    local modes_array
    modes_array=$(echo "$supported_modes" | jq -r '.[]')
    local has_local=false
    local has_github=false
    
    while IFS= read -r supported_mode; do
        if [[ "$supported_mode" == "local" ]]; then
            has_local=true
        elif [[ "$supported_mode" == "github" ]]; then
            has_github=true
        fi
    done <<< "$modes_array"
    
    if [[ "$has_local" != "true" || "$has_github" != "true" ]]; then
        log_error "存储模式支持验证失败，应该支持local和github模式: $supported_modes"
        return 1
    fi
    
    log_success "存储模式获取测试通过"
    return 0
}

# 测试存储模式切换到本地
test_switch_to_local_mode() {
    log_info "测试存储模式切换到本地"
    
    local switch_data='{
        "mode": "local",
        "saveCurrentData": true
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "存储模式切换请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    local mode
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$success" != "true" || "$mode" != "local" ]]; then
        log_error "存储模式切换到本地失败: $response"
        return 1
    fi
    
    # 验证模式切换成功
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/mode")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "模式切换后验证请求失败"
        return 1
    fi
    
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$mode" != "local" ]]; then
        log_error "存储模式切换验证失败，当前模式: $mode"
        return 1
    fi
    
    log_success "存储模式切换到本地测试通过"
    return 0
}

# 测试存储模式切换到GitHub
test_switch_to_github_mode() {
    log_info "测试存储模式切换到GitHub"
    
    # 首先配置GitHub
    local config_data='{
        "owner": "'"$GITHUB_OWNER"'",
        "repo": "'"$GITHUB_REPO"'",
        "token": "'"$GITHUB_TOKEN"'",
        "branch": "'"$GITHUB_BRANCH"'",
        "path": "'"$GITHUB_PATH"'"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config" "$config_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub配置失败"
        return 1
    fi
    
    # 切换到GitHub模式
    local switch_data='{
        "mode": "github",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "存储模式切换请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    local mode
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$success" != "true" || "$mode" != "github" ]]; then
        log_error "存储模式切换到GitHub失败: $response"
        return 1
    fi
    
    # 验证模式切换成功
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/mode")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "模式切换后验证请求失败"
        return 1
    fi
    
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$mode" != "github" ]]; then
        log_error "存储模式切换验证失败，当前模式: $mode"
        return 1
    fi
    
    log_success "存储模式切换到GitHub测试通过"
    return 0
}

# 测试存储模式切换时数据保存
test_switch_with_data_save() {
    log_info "测试存储模式切换时数据保存"
    
    # 创建测试数据
    local test_data='{"root":{"data":{"text":"模式切换测试数据"},"children":[{"data":{"text":"测试子节点"}}]}}'
    
    # 保存当前数据
    local save_data='{
        "data": '"$(echo "$test_data" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/data/save" "$save_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据保存请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "数据保存失败: $response"
        return 1
    fi
    
    # 切换存储模式
    local switch_data='{
        "mode": "local",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "存储模式切换请求失败"
        return 1
    fi
    
    # 验证数据是否保存
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据获取请求失败"
        return 1
    fi
    
    local data
    data=$(echo "$response" | jq -r '.data.content // empty')
    local actual_text
    actual_text=$(echo "$data" | jq -r '.root.data.text')
    
    if [[ "$actual_text" != "模式切换测试数据" ]]; then
        log_error "模式切换时数据保存验证失败: $data"
        return 1
    fi
    
    log_success "存储模式切换时数据保存测试通过"
    return 0
}

# 测试存储模式切换时数据加载
test_switch_with_data_load() {
    log_info "测试存储模式切换时数据加载"
    
    # 在本地模式下保存数据
    local local_data='{"root":{"data":{"text":"本地模式数据"},"children":[{"data":{"text":"本地子节点"}}]}}'
    
    local save_data='{
        "data": '"$(echo "$local_data" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/data/save" "$save_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "本地数据保存失败"
        return 1
    fi
    
    # 切换到GitHub模式
    local switch_data='{
        "mode": "github",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "切换到GitHub模式失败"
        return 1
    fi
    
    # 在GitHub模式下保存数据
    local github_data='{"root":{"data":{"text":"GitHub模式数据"},"children":[{"data":{"text":"GitHub子节点"}}]}}'
    
    save_data='{
        "data": '"$(echo "$github_data" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/data/save" "$save_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub数据保存失败"
        return 1
    fi
    
    # 切换回本地模式
    switch_data='{
        "mode": "local",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "切换回本地模式失败"
        return 1
    fi
    
    # 验证是否加载了本地数据
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据获取请求失败"
        return 1
    fi
    
    local data
    data=$(echo "$response" | jq -r '.data.content // empty')
    local actual_text
    actual_text=$(echo "$data" | jq -r '.root.data.text')
    
    if [[ "$actual_text" != "本地模式数据" ]]; then
        log_error "模式切换时数据加载验证失败，期望本地数据，实际: $actual_text"
        return 1
    fi
    
    log_success "存储模式切换时数据加载测试通过"
    return 0
}

# 测试存储模式切换数据保护
test_switch_data_protection() {
    log_info "测试存储模式切换数据保护"
    
    # 创建测试数据
    local test_data='{"root":{"data":{"text":"数据保护测试数据"},"children":[{"data":{"text":"保护子节点"}}]}}'
    
    # 保存数据
    local save_data='{
        "data": '"$(echo "$test_data" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/data/save" "$save_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据保存失败"
        return 1
    fi
    
    # 尝试切换到不支持的存储模式
    local switch_data='{
        "mode": "unsupported",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data" 2>/dev/null)
    exit_code=$?
    
    # 应该返回错误
    if [[ $exit_code -eq 0 ]]; then
        local success
        success=$(echo "$response" | jq -r '.data.success // true')
        if [[ "$success" == "true" ]]; then
            log_error "数据保护测试失败，应该拒绝不支持的存储模式"
            return 1
        fi
    fi
    
    # 验证数据未被破坏
    response=$(http_request "GET" "$TEST_SERVER_URL/api/storage/data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据获取请求失败"
        return 1
    fi
    
    local data
    data=$(echo "$response" | jq -r '.data.content // empty')
    local actual_text
    actual_text=$(echo "$data" | jq -r '.root.data.text')
    
    if [[ "$actual_text" != "数据保护测试数据" ]]; then
        log_error "数据保护验证失败，数据被破坏: $data"
        return 1
    fi
    
    log_success "存储模式切换数据保护测试通过"
    return 0
}

# 测试存储模式切换权限控制
test_switch_permission_control() {
    log_info "测试存储模式切换权限控制"
    
    # 清除GitHub配置
    local response
    response=$(http_request "DELETE" "$TEST_SERVER_URL/api/github/config")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub配置清除失败"
        return 1
    fi
    
    # 尝试切换到GitHub模式（未配置）
    local switch_data='{
        "mode": "github",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data" 2>/dev/null)
    exit_code=$?
    
    # 应该返回错误
    if [[ $exit_code -eq 0 ]]; then
        local success
        success=$(echo "$response" | jq -r '.data.success // true')
        if [[ "$success" == "true" ]]; then
            log_error "权限控制测试失败，未配置GitHub时应该拒绝切换到GitHub模式"
            return 1
        fi
    fi
    
    # 配置GitHub
    local config_data='{
        "owner": "'"$GITHUB_OWNER"'",
        "repo": "'"$GITHUB_REPO"'",
        "token": "'"$GITHUB_TOKEN"'",
        "branch": "'"$GITHUB_BRANCH"'",
        "path": "'"$GITHUB_PATH"'"
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config" "$config_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub配置失败"
        return 1
    fi
    
    # 现在应该可以切换到GitHub模式
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置后切换到GitHub模式失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    local mode
    mode=$(echo "$response" | jq -r '.data.mode // empty')
    
    if [[ "$success" != "true" || "$mode" != "github" ]]; then
        log_error "配置后切换到GitHub模式验证失败: $response"
        return 1
    fi
    
    log_success "存储模式切换权限控制测试通过"
    return 0
}

# 测试存储模式状态同步
test_mode_state_sync() {
    log_info "测试存储模式状态同步"
    
    # 切换到本地模式
    local switch_data='{
        "mode": "local",
        "saveCurrentData": true
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "切换到本地模式失败"
        return 1
    fi
    
    # 检查工具栏状态
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/state")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "工具栏状态获取失败"
        return 1
    fi
    
    local storage_mode
    storage_mode=$(echo "$response" | jq -r '.data.storageMode // empty')
    
    if [[ "$storage_mode" != "local" ]]; then
        log_error "存储模式状态同步失败，工具栏状态: $storage_mode"
        return 1
    fi
    
    # 切换到GitHub模式
    switch_data='{
        "mode": "github",
        "saveCurrentData": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/storage/mode/switch" "$switch_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "切换到GitHub模式失败"
        return 1
    fi
    
    # 检查工具栏状态
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/state")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "工具栏状态获取失败"
        return 1
    fi
    
    storage_mode=$(echo "$response" | jq -r '.data.storageMode // empty')
    
    if [[ "$storage_mode" != "github" ]]; then
        log_error "存储模式状态同步失败，工具栏状态: $storage_mode"
        return 1
    fi
    
    log_success "存储模式状态同步测试通过"
    return 0
}

# 运行存储模式切换测试套件
run_storage_mode_tests() {
    log_info "开始运行GitHub存储模式切换测试套件 (FR-005)"
    
    # 检查必要的环境变量
    if ! check_required_vars "GITHUB_TOKEN" "GITHUB_OWNER" "GITHUB_REPO"; then
        log_error "缺少必要的环境变量，跳过存储模式切换测试"
        return 1
    fi
    
    # 检查GitHub连接
    if ! check_github_connection; then
        log_error "GitHub连接检查失败，跳过存储模式切换测试"
        return 1
    fi
    
    # 检查仓库访问权限
    if ! check_repo_access; then
        log_error "仓库访问权限检查失败，跳过存储模式切换测试"
        return 1
    fi
    
    # 等待服务启动
    if ! wait_for_service "$TEST_SERVER_URL/api/health" 30 2; then
        log_error "服务启动检查失败，跳过存储模式切换测试"
        return 1
    fi
    
    # 执行测试用例
    test_case "存储模式获取" "test_get_storage_mode"
    test_case "存储模式切换到本地" "test_switch_to_local_mode"
    test_case "存储模式切换到GitHub" "test_switch_to_github_mode"
    test_case "存储模式切换时数据保存" "test_switch_with_data_save"
    test_case "存储模式切换时数据加载" "test_switch_with_data_load"
    test_case "存储模式切换数据保护" "test_switch_data_protection"
    test_case "存储模式切换权限控制" "test_switch_permission_control"
    test_case "存储模式状态同步" "test_mode_state_sync"
    
    log_info "GitHub存储模式切换测试套件执行完成"
}

# 如果直接运行此脚本，则执行测试套件
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 加载配置
    load_config "$(dirname "$0")/test-config.conf"
    
    # 初始化测试环境
    init_test_env
    
    # 运行测试
    run_storage_mode_tests
    
    # 打印测试结果
    print_test_results
    exit $?
fi