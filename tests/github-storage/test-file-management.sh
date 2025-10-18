#!/bin/bash

# GitHub文件管理测试用例 (FR-002)
# 测试文件的增删改查操作

# 加载测试工具函数
source "$(dirname "$0")/test-utils.sh"

# 测试文件列表获取功能
test_get_file_list() {
    log_info "测试文件列表获取功能"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "文件列表获取请求失败"
        return 1
    fi
    
    # 验证响应格式
    local is_array
    is_array=$(echo "$response" | jq 'if type == "array" then true else false end')
    
    if [[ "$is_array" != "true" ]]; then
        log_error "文件列表响应格式错误，应该是数组: $response"
        return 1
    fi
    
    log_success "文件列表获取功能测试通过"
    return 0
}

# 测试文件创建功能
test_create_file() {
    log_info "测试文件创建功能"
    
    local file_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "content": '"$(echo "$TEST_FILE_CONTENT" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "文件创建请求失败"
        return 1
    fi
    
    local sha
    sha=$(echo "$response" | jq -r '.data.sha // empty')
    
    if [[ -z "$sha" ]]; then
        log_error "文件创建失败，未返回SHA: $response"
        return 1
    fi
    
    log_success "文件创建功能测试通过"
    return 0
}

# 测试文件读取功能
test_read_file() {
    log_info "测试文件读取功能"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files/read?filename=$TEST_FILE_NAME")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "文件读取请求失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    
    if [[ -z "$content" ]]; then
        log_error "文件读取失败，未返回内容: $response"
        return 1
    fi
    
    # 验证文件内容
    local expected_root_text
    expected_root_text=$(echo "$TEST_FILE_CONTENT" | jq -r '.root.data.text')
    local actual_root_text
    actual_root_text=$(echo "$content" | jq -r '.root.data.text')
    
    if [[ "$expected_root_text" != "$actual_root_text" ]]; then
        log_error "文件内容验证失败，期望: $expected_root_text, 实际: $actual_root_text"
        return 1
    fi
    
    log_success "文件读取功能测试通过"
    return 0
}

# 测试文件更新功能
test_update_file() {
    log_info "测试文件更新功能"
    
    local updated_content='{"root":{"data":{"text":"更新后的思维导图"},"children":[{"data":{"text":"更新的子节点1"}},{"data":{"text":"更新的子节点2"}}]}}'
    
    local file_data='{
        "filename": "'"$TEST_FILE_NAME"'",
        "content": '"$(echo "$updated_content" | jq -R -s '.')"',
        "message": "更新测试文件"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "文件更新请求失败"
        return 1
    fi
    
    local sha
    sha=$(echo "$response" | jq -r '.data.sha // empty')
    
    if [[ -z "$sha" ]]; then
        log_error "文件更新失败，未返回SHA: $response"
        return 1
    fi
    
    # 验证更新后的内容
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files/read?filename=$TEST_FILE_NAME")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "更新后文件读取请求失败"
        return 1
    fi
    
    local content
    content=$(echo "$response" | jq -r '.data.content // empty')
    local actual_root_text
    actual_root_text=$(echo "$content" | jq -r '.root.data.text')
    
    if [[ "$actual_root_text" != "更新后的思维导图" ]]; then
        log_error "文件更新验证失败，内容未正确更新: $content"
        return 1
    fi
    
    log_success "文件更新功能测试通过"
    return 0
}

# 测试文件删除功能
test_delete_file() {
    log_info "测试文件删除功能"
    
    # 首先获取文件SHA
    local list_response
    list_response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "获取文件列表请求失败"
        return 1
    fi
    
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "$TEST_FILE_NAME" '.[] | select(.name == $filename)')
    
    if [[ -z "$file_info" ]]; then
        log_error "未找到要删除的文件: $TEST_FILE_NAME"
        return 1
    fi
    
    local sha
    sha=$(echo "$file_info" | jq -r '.sha')
    
    local delete_data='{
        "path": "'"$GITHUB_PATH/$TEST_FILE_NAME"'",
        "sha": "'"$sha"'"
    }'
    
    local response
    response=$(http_request "DELETE" "$TEST_SERVER_URL/api/github/files/delete" "$delete_data")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "文件删除请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    
    if [[ "$success" != "true" ]]; then
        log_error "文件删除失败: $response"
        return 1
    fi
    
    # 验证文件已删除
    response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files/read?filename=$TEST_FILE_NAME")
    exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        local content
        content=$(echo "$response" | jq -r '.data.content // empty')
        if [[ -n "$content" ]]; then
            log_error "文件删除验证失败，文件仍然存在"
            return 1
        fi
    fi
    
    log_success "文件删除功能测试通过"
    return 0
}

# 测试文件名验证
test_filename_validation() {
    log_info "测试文件名验证"
    
    # 测试无效文件名
    local invalid_filenames=("../test.smm" "/test.smm" "test/../smm" "")
    
    for filename in "${invalid_filenames[@]}"; do
        local file_data='{
            "filename": "'"$filename"'",
            "content": '"$(echo "$TEST_FILE_CONTENT" | jq -R -s '.')"'
        }'
        
        local response
        response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data" 2>/dev/null)
        local exit_code=$?
        
        # 应该返回错误状态码或错误响应
        if [[ $exit_code -eq 0 ]]; then
            local success
            success=$(echo "$response" | jq -r '.data.success // true')
            if [[ "$success" == "true" ]]; then
                log_error "文件名验证失败，应该拒绝无效文件名: $filename"
                return 1
            fi
        fi
    done
    
    log_success "文件名验证测试通过"
    return 0
}

# 测试文件内容验证
test_content_validation() {
    log_info "测试文件内容验证"
    
    # 测试无效JSON内容
    local invalid_content='{"invalid": json}'
    
    local file_data='{
        "filename": "test-invalid-content.smm",
        "content": "'"$invalid_content"'"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data" 2>/dev/null)
    local exit_code=$?
    
    # 应该返回错误状态码或错误响应
    if [[ $exit_code -eq 0 ]]; then
        local success
        success=$(echo "$response" | jq -r '.data.success // true')
        if [[ "$success" == "true" ]]; then
            log_error "内容验证失败，应该拒绝无效JSON内容"
            return 1
        fi
    fi
    
    log_success "文件内容验证测试通过"
    return 0
}

# 测试大文件处理
test_large_file_handling() {
    log_info "测试大文件处理"
    
    # 创建一个较大的测试内容
    local large_content='{"root":{"data":{"text":"大文件测试"},"children":['
    for i in {1..100}; do
        large_content+='{"data":{"text":"节点'$i'"}},'
    done
    large_content=${large_content%','}']}}'
    
    local file_data='{
        "filename": "test-large-file.smm",
        "content": '"$(echo "$large_content" | jq -R -s '.')"'
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/github/files/save" "$file_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "大文件处理请求失败"
        return 1
    fi
    
    local sha
    sha=$(echo "$response" | jq -r '.data.sha // empty')
    
    if [[ -z "$sha" ]]; then
        log_error "大文件保存失败，未返回SHA: $response"
        return 1
    fi
    
    # 清理测试文件
    local list_response
    list_response=$(http_request "GET" "$TEST_SERVER_URL/api/github/files")
    local file_info
    file_info=$(echo "$list_response" | jq --arg filename "test-large-file.smm" '.[] | select(.name == $filename)')
    local file_sha
    file_sha=$(echo "$file_info" | jq -r '.sha')
    
    if [[ -n "$file_sha" ]]; then
        local delete_data='{
            "path": "'"$GITHUB_PATH/test-large-file.smm"'",
            "sha": "'"$file_sha"'"
        }'
        http_request "DELETE" "$TEST_SERVER_URL/api/github/files/delete" "$delete_data" > /dev/null 2>&1
    fi
    
    log_success "大文件处理测试通过"
    return 0
}

# 运行文件管理测试套件
run_file_management_tests() {
    log_info "开始运行GitHub文件管理测试套件 (FR-002)"
    
    # 检查必要的环境变量
    if ! check_required_vars "GITHUB_TOKEN" "GITHUB_OWNER" "GITHUB_REPO"; then
        log_error "缺少必要的环境变量，跳过文件管理测试"
        return 1
    fi
    
    # 检查GitHub连接
    if ! check_github_connection; then
        log_error "GitHub连接检查失败，跳过文件管理测试"
        return 1
    fi
    
    # 检查仓库访问权限
    if ! check_repo_access; then
        log_error "仓库访问权限检查失败，跳过文件管理测试"
        return 1
    fi
    
    # 等待服务启动
    if ! wait_for_service "$TEST_SERVER_URL/api/health" 30 2; then
        log_error "服务启动检查失败，跳过文件管理测试"
        return 1
    fi
    
    # 执行测试用例
    test_case "文件列表获取功能" "test_get_file_list"
    test_case "文件创建功能" "test_create_file"
    test_case "文件读取功能" "test_read_file"
    test_case "文件更新功能" "test_update_file"
    test_case "文件删除功能" "test_delete_file"
    test_case "文件名验证" "test_filename_validation"
    test_case "文件内容验证" "test_content_validation"
    test_case "大文件处理" "test_large_file_handling"
    
    log_info "GitHub文件管理测试套件执行完成"
}

# 如果直接运行此脚本，则执行测试套件
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 加载配置
    load_config "$(dirname "$0")/test-config.conf"
    
    # 初始化测试环境
    init_test_env
    
    # 运行测试
    run_file_management_tests
    
    # 打印测试结果
    print_test_results
    exit $?
fi