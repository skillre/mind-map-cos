#!/bin/bash

# GitHub实时保存功能测试用例 (FR-003)
# 测试自动保存和定时保存功能

# 加载测试工具函数
source "$(dirname "$0")/test-utils.sh"

# 测试自动保存启动功能
test_start_auto_save() {
    log_info "测试自动保存启动功能"
    
    local auto_save_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "interval": '"$AUTO_SAVE_INTERVAL"',
        "enabled": true
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/start" "$auto_save_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存启动请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "自动保存启动失败: $response"
        return 1
    fi
    
    log_success "自动保存启动功能测试通过"
    return 0
}

# 测试自动保存停止功能
test_stop_auto_save() {
    log_info "测试自动保存停止功能"
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/stop")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存停止请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "自动保存停止失败: $response"
        return 1
    fi
    
    log_success "自动保存停止功能测试通过"
    return 0
}

# 测试自动保存状态查询
test_auto_save_status() {
    log_info "测试自动保存状态查询"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/auto-save/status")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存状态查询请求失败"
        return 1
    fi
    
    local enabled
    enabled=$(echo "$response" | jq -r '.data.enabled // empty')
    local interval
    interval=$(echo "$response" | jq -r '.data.interval // empty')
    
    if [[ -z "$enabled" || -z "$interval" ]]; then
        log_error "自动保存状态查询失败，数据不完整: $response"
        return 1
    fi
    
    log_success "自动保存状态查询功能测试通过"
    return 0
}

# 测试自动保存间隔设置
test_auto_save_interval() {
    log_info "测试自动保存间隔设置"
    
    local test_intervals=("3000" "5000" "10000")
    
    for interval in "${test_intervals[@]}"; do
        local interval_data='{
            "interval": '"$interval"'
        }'
        
        local response
        response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/interval" "$interval_data")
        local exit_code=$?
        
        if [[ $exit_code -ne 0 ]]; then
            log_error "自动保存间隔设置请求失败: $interval"
            return 1
        fi
        
        local success
        success=$(echo "$response" | jq -r '.data.success // false')
        
        if [[ "$success" != "true" ]]; then
            log_error "自动保存间隔设置失败: $interval - $response"
            return 1
        fi
        
        # 验证间隔设置
        response=$(http_request "GET" "$TEST_SERVER_URL/api/github/auto-save/status")
        exit_code=$?
        
        if [[ $exit_code -ne 0 ]]; then
            log_error "间隔设置后状态查询失败"
            return 1
        fi
        
        local actual_interval
        actual_interval=$(echo "$response" | jq -r '.data.interval // empty')
        
        if [[ "$actual_interval" != "$interval" ]]; then
            log_error "自动保存间隔验证失败，期望: $interval, 实际: $actual_interval"
            return 1
        fi
    done
    
    log_success "自动保存间隔设置测试通过"
    return 0
}

# 测试自动保存数据变化检测
test_auto_save_data_change() {
    log_info "测试自动保存数据变化检测"
    
    # 创建测试文件
    local file_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "content": '"$(echo "$TEST_FILE_CONTENT" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "测试文件创建失败"
        return 1
    fi
    
    # 启动自动保存
    local auto_save_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "interval": 2000,
        "enabled": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/start" "$auto_save_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存启动失败"
        return 1
    fi
    
    # 等待自动保存启动
    sleep 3
    
    # 模拟数据变化
    local updated_content='{"root":{"data":{"text":"自动保存测试"},"children":[{"data":{"text":"自动保存子节点"}}]}}'
    local update_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/trigger" "$update_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据变化触发失败"
        return 1
    fi
    
    # 等待自动保存执行
    sleep 3
    
    # 验证文件是否被自动保存
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files/read?filename=$TEST_FILE_NAME")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存后文件读取失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    local actual_text
    actual_text=$(echo "$content" | jq -r '.root.data.text')
    
    if [[ "$actual_text" != "自动保存测试" ]]; then
        log_error "自动保存数据变化检测失败，内容未更新: $content"
        return 1
    fi
    
    # 停止自动保存
    http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/stop" > /dev/null 2>&1
    
    log_success "自动保存数据变化检测测试通过"
    return 0
}

# 测试自动保存网络异常处理
test_auto_save_network_error() {
    log_info "测试自动保存网络异常处理"
    
    # 创建测试文件
    local file_data='{
        "filename": "test-auto-save-error.smm",
        "content": '"$(echo "$TEST_FILE_CONTENT" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "测试文件创建失败"
        return 1
    fi
    
    # 启动自动保存
    local auto_save_data='{
        "filename": "test-auto-save-error.smm",
        "interval": 2000,
        "enabled": true
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/start" "$auto_save_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存启动失败"
        return 1
    fi
    
    # 等待自动保存启动
    sleep 3
    
    # 模拟网络异常（使用无效的GitHub token）
    local original_token="$GITHUB_TOKEN"
    GITHUB_TOKEN="invalid_token_for_testing"
    
    local updated_content='{"root":{"data":{"text":"网络异常测试"}}}'
    local update_data='{
        "filename": "test-auto-save-error.smm",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/trigger" "$update_data")
    exit_code=$?
    
    # 恢复原始token
    GITHUB_TOKEN="$original_token"
    
    # 等待自动保存执行
    sleep 3
    
    # 检查自动保存状态（应该显示错误）
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/auto-save/status")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "网络异常后状态查询失败"
        return 1
    fi
    
    local error_count
    error_count=$(echo "$response" | jq -r '.data.errorCount // 0')
    
    if [[ "$error_count" -eq 0 ]]; then
        log_error "网络异常处理失败，应该记录错误: $response"
        return 1
    fi
    
    # 停止自动保存
    http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/stop" > /dev/null 2>&1
    
    # 清理测试文件
    local list_response
    list_response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files")
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "test-auto-save-error.smm" '.[] | select(.name == $filename)')
    local file_sha
    file_sha=$(echo "$file_info" | jq -r '.sha')
    
    if [[ -n "$file_sha" ]]; then
        local delete_data='{
            "path": "'"$GITHUB_PATH/test-auto-save-error.smm"'",
            "sha": "'"$file_sha"'"
        }'
        http_request "DELETE" "$TEST_SERVER_URL/api/github/files/delete" "$delete_data" > /dev/null 2>&1
    fi
    
    log_success "自动保存网络异常处理测试通过"
    return 0
}

# 测试自动保存重试机制
test_auto_save_retry() {
    log_info "测试自动保存重试机制"
    
    # 创建测试文件
    local file_data='{
        "filename": "test-auto-save-retry.smm",
        "content": '"$(echo "$TEST_FILE_CONTENT" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "测试文件创建失败"
        return 1
    fi
    
    # 启动自动保存（设置较短间隔用于测试）
    local auto_save_data='{
        "filename": "test-auto-save-retry.smm",
        "interval": 1000,
        "enabled": true,
        "maxRetries": 3,
        "retryDelay": 1000
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/start" "$auto_save_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "自动保存启动失败"
        return 1
    fi
    
    # 等待自动保存启动
    sleep 2
    
    # 模拟数据变化
    local updated_content='{"root":{"data":{"text":"重试机制测试"}}}'
    local update_data='{
        "filename": "test-auto-save-retry.smm",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"'
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/trigger" "$update_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "数据变化触发失败"
        return 1
    fi
    
    # 等待重试机制执行
    sleep 5
    
    # 检查重试状态
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/auto-save/status")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "重试后状态查询失败"
        return 1
    fi
    
    local retry_count
    retry_count=$(echo "$response" | jq -r '.data.retryCount // 0')
    
    if [[ "$retry_count" -lt 0 ]]; then
        log_error "重试机制测试失败，重试计数异常: $response"
        return 1
    fi
    
    # 停止自动保存
    http_request "POST" "$TEST_SERVER_URL/api/github/auto-save/stop" > /dev/null 2>&1
    
    # 清理测试文件
    local list_response
    list_response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files")
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "test-auto-save-retry.smm" '.[] | select(.name == $filename)')
    local file_sha
    file_sha=$(echo "$file_info" | jq -r '.sha')
    
    if [[ -n "$file_sha" ]]; then
        local delete_data='{
            "path": "'"$GITHUB_PATH/test-auto-save-retry.smm"'",
            "sha": "'"$file_sha"'"
        }'
        http_request "DELETE" "$TEST_SERVER_URL/api/github/files/delete" "$delete_data" > /dev/null 2>&1
    fi
    
    log_success "自动保存重试机制测试通过"
    return 0
}

# 运行实时保存测试套件
run_auto_save_tests() {
    log_info "开始运行GitHub实时保存测试套件 (FR-003)"
    
    # 检查必要的环境变量
    if ! check_required_vars "GITHUB_TOKEN" "GITHUB_OWNER" "GITHUB_REPO"; then
        log_error "缺少必要的环境变量，跳过实时保存测试"
        return 1
    fi
    
    # 检查GitHub连接
    if ! check_github_connection; then
        log_error "GitHub连接检查失败，跳过实时保存测试"
        return 1
    fi
    
    # 检查仓库访问权限
    if ! check_repo_access; then
        log_error "仓库访问权限检查失败，跳过实时保存测试"
        return 1
    fi
    
    # 等待服务启动
    if ! wait_for_service "$TEST_SERVER_URL/api/health" 30 2; then
        log_error "服务启动检查失败，跳过实时保存测试"
        return 1
    fi
    
    # 执行测试用例
    test_case "自动保存启动功能" "test_start_auto_save"
    test_case "自动保存停止功能" "test_stop_auto_save"
    test_case "自动保存状态查询" "test_auto_save_status"
    test_case "自动保存间隔设置" "test_auto_save_interval"
    test_case "自动保存数据变化检测" "test_auto_save_data_change"
    test_case "自动保存网络异常处理" "test_auto_save_network_error"
    test_case "自动保存重试机制" "test_auto_save_retry"
    
    log_info "GitHub实时保存测试套件执行完成"
}

# 如果直接运行此脚本，则执行测试套件
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 加载配置
    load_config "$(dirname "$0")/test-config.conf"
    
    # 初始化测试环境
    init_test_env
    
    # 运行测试
    run_auto_save_tests
    
    # 打印测试结果
    print_test_results
    exit $?
fi