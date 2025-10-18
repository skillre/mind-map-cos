#!/bin/bash

# GitHub工具栏集成测试用例 (FR-004)
# 测试GitHub功能按钮集成和工具栏功能

# 加载测试工具函数
source "$(dirname "$0")/test-utils.sh"

# 测试工具栏GitHub按钮显示
test_toolbar_github_button_display() {
    log_info "测试工具栏GitHub按钮显示"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/components")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "工具栏组件获取请求失败"
        return 1
    fi
    
    local github_button
    github_button=$(echo "$response" | jq -r '.data[] | select(.type == "github") // empty')
    
    if [[ -z "$github_button" ]]; then
        log_error "工具栏中未找到GitHub按钮: $response"
        return 1
    fi
    
    local button_text
    button_text=$(echo "$github_button" | jq -r '.text // empty')
    local button_icon
    button_icon=$(echo "$github_button" | jq -r '.icon // empty')
    local button_visible
    button_visible=$(echo "$github_button" | jq -r '.visible // false')
    
    if [[ -z "$button_text" || -z "$button_icon" || "$button_visible" != "true" ]]; then
        log_error "GitHub按钮配置不完整: $github_button"
        return 1
    fi
    
    log_success "工具栏GitHub按钮显示测试通过"
    return 0
}

# 测试GitHub按钮状态管理
test_github_button_state() {
    log_info "测试GitHub按钮状态管理"
    
    # 测试未配置状态
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/state")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub按钮状态获取请求失败"
        return 1
    fi
    
    local configured
    configured=$(echo "$response" | jq -r '.data.configured // false')
    local connected
    connected=$(echo "$response" | jq -r '.data.connected // false')
    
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
    
    # 重新检查状态
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/state")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置后状态获取失败"
        return 1
    fi
    
    configured=$(echo "$response" | jq -r '.data.configured // false')
    connected=$(echo "$response" | jq -r '.data.connected // false')
    
    if [[ "$configured" != "true" ]]; then
        log_error "GitHub按钮状态配置失败: $response"
        return 1
    fi
    
    log_success "GitHub按钮状态管理测试通过"
    return 0
}

# 测试GitHub功能菜单
test_github_function_menu() {
    log_info "测试GitHub功能菜单"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/menu")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub功能菜单获取请求失败"
        return 1
    fi
    
    local menu_items
    menu_items=$(echo "$response" | jq -r '.data.items // empty')
    
    if [[ -z "$menu_items" ]]; then
        log_error "GitHub功能菜单为空: $response"
        return 1
    fi
    
    # 检查必要的菜单项
    local expected_items=("配置" "文件管理" "自动保存" "存储模式")
    local item_count
    item_count=$(echo "$menu_items" | jq 'length')
    
    if [[ $item_count -lt ${#expected_items[@]} ]]; then
        log_error "GitHub功能菜单项不足，期望至少${#expected_items[@]}个，实际$item_count个"
        return 1
    fi
    
    for item in "${expected_items[@]}"; do
        local found
        found=$(echo "$menu_items" | jq --arg item "$item" '.[] | select(.text == $item) // empty')
        
        if [[ -z "$found" ]]; then
            log_error "GitHub功能菜单中缺少项: $item"
            return 1
        fi
    done
    
    log_success "GitHub功能菜单测试通过"
    return 0
}

# 测试GitHub按钮点击事件
test_github_button_click() {
    log_info "测试GitHub按钮点击事件"
    
    local click_data='{
        "button": "github",
        "action": "click"
    }'
    
    local response
    response=$(http_request "POST" "$TEST_SERVER_URL/api/toolbar/github/click" "$click_data")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub按钮点击事件请求失败"
        return 1
    fi
    
    local success
    success=$(echo "$response" | jq -r '.data.success // false')
    local action
    action=$(echo "$response" | jq -r '.data.action // empty')
    
    if [[ "$success" != "true" || -z "$action" ]]; then
        log_error "GitHub按钮点击事件处理失败: $response"
        return 1
    fi
    
    log_success "GitHub按钮点击事件测试通过"
    return 0
}

# 测试GitHub菜单项点击事件
test_github_menu_item_click() {
    log_info "测试GitHub菜单项点击事件"
    
    local menu_items=("配置" "文件管理" "自动保存" "存储模式")
    
    for item in "${menu_items[@]}"; do
        local click_data='{
            "menu": "github",
            "item": "'"$item"'",
            "action": "click"
        }'
        
        local response
        response=$(http_request "POST" "$TEST_SERVER_URL/api/toolbar/github/menu/click" "$click_data")
        local exit_code=$?
        
        if [[ $exit_code -ne 0 ]]; then
            log_error "GitHub菜单项点击事件请求失败: $item"
            return 1
        fi
        
        local success
        success=$(echo "$response" | jq -r '.data.success // false')
        local action
        action=$(echo "$response" | jq -r '.data.action // empty')
        
        if [[ "$success" != "true" || -z "$action" ]]; then
            log_error "GitHub菜单项点击事件处理失败: $item - $response"
            return 1
        fi
    done
    
    log_success "GitHub菜单项点击事件测试通过"
    return 0
}

# 测试工具栏按钮权限控制
test_toolbar_button_permissions() {
    log_info "测试工具栏按钮权限控制"
    
    # 测试未配置时的按钮状态
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/permissions")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "工具栏按钮权限获取请求失败"
        return 1
    fi
    
    local can_config
    can_config=$(echo "$response" | jq -r '.data.canConfig // true')
    local can_manage_files
    can_manage_files=$(echo "$response" | jq -r '.data.canManageFiles // false')
    local can_auto_save
    can_auto_save=$(echo "$response" | jq -r '.data.canAutoSave // false')
    
    if [[ "$can_config" != "true" ]]; then
        log_error "未配置时应该允许配置: $response"
        return 1
    fi
    
    if [[ "$can_manage_files" != "false" || "$can_auto_save" != "false" ]]; then
        log_error "未配置时应该禁止文件管理和自动保存: $response"
        return 1
    fi
    
    # 配置GitHub后重新检查权限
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
    
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/permissions")
    exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "配置后权限获取失败"
        return 1
    fi
    
    can_config=$(echo "$response" | jq -r '.data.canConfig // false')
    can_manage_files=$(echo "$response" | jq -r '.data.canManageFiles // false')
    can_auto_save=$(echo "$response" | jq -r '.data.canAutoSave // false')
    
    if [[ "$can_config" != "true" || "$can_manage_files" != "true" || "$can_auto_save" != "true" ]]; then
        log_error "配置后应该允许所有功能: $response"
        return 1
    fi
    
    log_success "工具栏按钮权限控制测试通过"
    return 0
}

# 测试工具栏按钮样式
test_toolbar_button_styles() {
    log_info "测试工具栏按钮样式"
    
    local response
    response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/styles")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "工具栏按钮样式获取请求失败"
        return 1
    fi
    
    local styles
    styles=$(echo "$response" | jq -r '.data // empty')
    
    if [[ -z "$styles" ]]; then
        log_error "工具栏按钮样式为空: $response"
        return 1
    fi
    
    local button_style
    button_style=$(echo "$styles" | jq -r '.button // empty')
    local icon_style
    icon_style=$(echo "$styles" | jq -r '.icon // empty')
    local menu_style
    menu_style=$(echo "$styles" | jq -r '.menu // empty')
    
    if [[ -z "$button_style" || -z "$icon_style" || -z "$menu_style" ]]; then
        log_error "工具栏按钮样式不完整: $styles"
        return 1
    fi
    
    # 检查样式属性
    local button_color
    button_color=$(echo "$button_style" | jq -r '.color // empty')
    local button_size
    button_size=$(echo "$button_style" | jq -r '.size // empty')
    
    if [[ -z "$button_color" || -z "$button_size" ]]; then
        log_error "按钮样式属性不完整: $button_style"
        return 1
    fi
    
    log_success "工具栏按钮样式测试通过"
    return 0
}

# 测试工具栏按钮响应式设计
test_toolbar_button_responsive() {
    log_info "测试工具栏按钮响应式设计"
    
    local viewports=("mobile" "tablet" "desktop")
    
    for viewport in "${viewports[@]}"; do
        local response
        response=$(http_request "GET" "$TEST_SERVER_URL/api/toolbar/github/responsive?viewport=$viewport")
        local exit_code=$?
        
        if [[ $exit_code -ne 0 ]]; then
            log_error "工具栏按钮响应式设计请求失败: $viewport"
            return 1
        fi
        
        local layout
        layout=$(echo "$response" | jq -r '.data.layout // empty')
        local visible
        visible=$(echo "$response" | jq -r '.data.visible // false')
        
        if [[ -z "$layout" || "$visible" != "true" ]]; then
            log_error "工具栏按钮响应式设计失败: $viewport - $response"
            return 1
        fi
        
        # 检查不同视口的布局适配
        local button_position
        button_position=$(echo "$layout" | jq -r '.buttonPosition // empty')
        local menu_position
        menu_position=$(echo "$layout" | jq -r '.menuPosition // empty')
        
        if [[ -z "$button_position" || -z "$menu_position" ]]; then
            log_error "响应式布局配置不完整: $viewport - $layout"
            return 1
        fi
    done
    
    log_success "工具栏按钮响应式设计测试通过"
    return 0
}

# 运行工具栏集成测试套件
run_toolbar_integration_tests() {
    log_info "开始运行GitHub工具栏集成测试套件 (FR-004)"
    
    # 检查必要的环境变量
    if ! check_required_vars "GITHUB_TOKEN" "GITHUB_OWNER" "GITHUB_REPO"; then
        log_error "缺少必要的环境变量，跳过工具栏集成测试"
        return 1
    fi
    
    # 检查GitHub连接
    if ! check_github_connection; then
        log_error "GitHub连接检查失败，跳过工具栏集成测试"
        return 1
    fi
    
    # 检查仓库访问权限
    if ! check_repo_access; then
        log_error "仓库访问权限检查失败，跳过工具栏集成测试"
        return 1
    fi
    
    # 等待服务启动
    if ! wait_for_service "$TEST_SERVER_URL/api/health" 30 2; then
        log_error "服务启动检查失败，跳过工具栏集成测试"
        return 1
    fi
    
    # 执行测试用例
    test_case "工具栏GitHub按钮显示" "test_toolbar_github_button_display"
    test_case "GitHub按钮状态管理" "test_github_button_state"
    test_case "GitHub功能菜单" "test_github_function_menu"
    test_case "GitHub按钮点击事件" "test_github_button_click"
    test_case "GitHub菜单项点击事件" "test_github_menu_item_click"
    test_case "工具栏按钮权限控制" "test_toolbar_button_permissions"
    test_case "工具栏按钮样式" "test_toolbar_button_styles"
    test_case "工具栏按钮响应式设计" "test_toolbar_button_responsive"
    
    log_info "GitHub工具栏集成测试套件执行完成"
}

# 如果直接运行此脚本，则执行测试套件
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 加载配置
    load_config "$(dirname "$0")/test-config.conf"
    
    # 初始化测试环境
    init_test_env
    
    # 运行测试
    run_toolbar_integration_tests
    
    # 打印测试结果
    print_test_results
    exit $?
fi