#!/bin/bash

# GitHub存储配置测试用例 (FR-001)
# 测试GitHub仓库连接参数配置和验证功能

# 加载测试工具函数
source "$(dirname "$0")/test-utils.sh"

# 测试配置保存功能
test_save_config() {
    log_info "测试配置保存功能"
    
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
        log_error "配置保存请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "配置保存失败: $response"
        return 1
    fi
    
    log_success "配置保存功能测试通过"
    return 0
}

# 测试配置获取功能
test_get_config() {
    log_info "测试配置获取功能"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/config")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置获取请求失败"
        return 1
    fi
    
    local owner repo branch path
    owner=$(echo "$response" | jq -r '.data.owner // empty')
    repo=$(echo "$response" | jq -r '.data.repo // empty')
    branch=$(echo "$response" | jq -r '.data.branch // empty')
    path=$(echo "$response" | jq -r '.data.path // empty')
    
    if [[ -z "$owner" || -z "$repo" || -z "$branch" || -z "$path" ]]; then
        log_error "配置获取失败，数据不完整: $response"
        return 1
    fi
    
    log_success "配置获取功能测试通过"
    return 0
}

# 测试配置验证功能
test_validate_config() {
    log_info "测试配置验证功能"
    
    # 测试有效配置
    local valid_config='{
        "owner": "'"$GITHUB_OWNER"'",
        "repo": "'"$GITHUB_REPO"'",
        "token": "'"$GITHUB_TOKEN"'",
        "branch": "'"$GITHUB_BRANCH"'",
        "path": "'"$GITHUB_PATH"'"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config/validate" "$valid_config")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置验证请求失败"
        return 1
    fi
    
    local valid
    valid=$(echo "$response" | jq -r '.data.valid // false')
    
    if [[ "$valid" != "true" ]]; then
        log_error "有效配置验证失败: $response"
        return 1
    fi
    
    # 测试无效配置
    local invalid_config='{
        "owner": "invalid-owner",
        "repo": "invalid-repo",
        "token": "invalid-token",
        "branch": "main",
        "path": "mind-maps"
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config/validate" "$invalid_config")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "无效配置验证请求失败"
        return 1
    fi
    
    valid=$(echo "$response" | jq -r '.data.valid // false')
    
    if [[ "$valid" != "false" ]]; then
        log_error "无效配置验证失败，应该返回false: $response"
        return 1
    fi
    
    log_success "配置验证功能测试通过"
    return 0
}

# 测试配置清除功能
test_clear_config() {
    log_info "测试配置清除功能"
    
    local response
    response=$(http_request "DELETE" "$TEST_SERVER_URL/api/github/config")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置清除请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "配置清除失败: $response"
        return 1
    fi
    
    # 验证配置已清除
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/config")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置清除后验证请求失败"
        return 1
    fi
    
    local owner
    owner=$(echo "$response" | jq -r '.data.owner // empty')
    
    if [[ -n "$owner" ]]; then
        log_error "配置清除失败，配置仍然存在: $response"
        return 1
    fi
    
    log_success "配置清除功能测试通过"
    return 0
}

# 测试配置参数验证
test_config_parameter_validation() {
    log_info "测试配置参数验证"
    
    # 测试缺少必要参数
    local incomplete_config='{
        "owner": "'"$GITHUB_OWNER"'",
        "repo": "'"$GITHUB_REPO"'"
        # 缺少token
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config" "$incomplete_config")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "参数验证请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "false" ]]; then
        log_error "参数验证失败，应该拒绝不完整配置: $response"
        return 1
    fi
    
    # 测试空参数
    local empty_config='{
        "owner": "",
        "repo": "",
        "token": "",
        "branch": "",
        "path": ""
    }'
    
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/config" "$empty_config")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "空参数验证请求失败"
        return 1
    fi
    
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "false" ]]; then
        log_error "空参数验证失败，应该拒绝空配置: $response"
        return 1
    fi
    
    log_success "配置参数验证测试通过"
    return 0
}

# 运行配置测试套件
run_config_tests() {
    log_info "开始运行GitHub存储配置测试套件 (FR-001)"
    
    # 检查必要的环境变量
    if ! check_required_vars "GITHUB_TOKEN" "GITHUB_OWNER" "GITHUB_REPO"; then
        log_error "缺少必要的环境变量，跳过配置测试"
        return 1
    fi
    
    # 检查GitHub连接
    if ! check_github_connection; then
        log_error "GitHub连接检查失败，跳过配置测试"
        return 1
    fi
    
    # 检查仓库访问权限
    if ! check_repo_access; then
        log_error "仓库访问权限检查失败，跳过配置测试"
        return 1
    fi
    
    # 等待服务启动
    if ! wait_for_service "$TEST_SERVER_URL/api/health" 30 2; then
        log_error "服务启动检查失败，跳过配置测试"
        return 1
    fi
    
    # 执行测试用例
    test_case "配置保存功能" "test_save_config"
    test_case "配置获取功能" "test_get_config"
    test_case "配置验证功能" "test_validate_config"
    test_case "配置参数验证" "test_config_parameter_validation"
    test_case "配置清除功能" "test_clear_config"
    
    log_info "GitHub存储配置测试套件执行完成"
}

# 如果直接运行此脚本，则执行测试套件
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 加载配置
    load_config "$(dirname "$0")/test-config.conf"
    
    # 初始化测试环境
    init_test_env
    
    # 运行测试
    run_config_tests
    
    # 打印测试结果
    print_test_results
    exit $?
fi