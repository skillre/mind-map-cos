#!/bin/bash

# GitHub存储功能测试工具函数库
# 提供通用的测试功能和工具函数

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# 加载配置文件
load_config() {
    local config_file="$1"
    if [[ -f "$config_file" ]]; then
        source "$config_file"
        log_info "配置文件加载成功: $config_file"
    else
        log_error "配置文件不存在: $config_file"
        exit 1
    fi
}

# 检查必要的环境变量
check_required_vars() {
    local required_vars=("$@")
    local missing_vars=()
    
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var}" ]]; then
            missing_vars+=("$var")
        fi
    done
    
    if [[ ${#missing_vars[@]} -gt 0 ]]; then
        log_error "缺少必要的环境变量: ${missing_vars[*]}"
        return 1
    fi
    
    return 0
}

# 检查命令是否存在
check_command() {
    local cmd="$1"
    if ! command -v "$cmd" &> /dev/null; then
        log_error "命令不存在: $cmd"
        return 1
    fi
    return 0
}

# 检查必要的依赖
check_dependencies() {
    local deps=("curl" "jq")
    local missing_deps=()
    
    for dep in "${deps[@]}"; do
        if ! check_command "$dep"; then
            missing_deps+=("$dep")
        fi
    done
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        log_error "缺少必要的依赖: ${missing_deps[*]}"
        log_info "请安装缺少的依赖后再运行测试"
        return 1
    fi
    
    log_success "所有依赖检查通过"
    return 0
}

# HTTP请求函数
http_request() {
    local method="$1"
    local url="$2"
    local data="$3"
    local headers="$4"
    local timeout="${CURL_TIMEOUT:-30}"
    
    local curl_cmd="curl -s -X \"$method\""
    curl_cmd="$curl_cmd --connect-timeout $timeout"
    curl_cmd="$curl_cmd --max-time $timeout"
    curl_cmd="$curl_cmd -H \"Content-Type: application/json\""
    
    if [[ -n "$headers" ]]; then
        curl_cmd="$curl_cmd $headers"
    fi
    
    if [[ -n "$data" ]]; then
        curl_cmd="$curl_cmd -d \"$data\""
    fi
    
    curl_cmd="$curl_cmd \"$url\""
    
    log_info "执行HTTP请求: $method $url"
    eval "$curl_cmd"
}

# GitHub API请求函数
github_api_request() {
    local method="$1"
    local endpoint="$2"
    local data="$3"
    
    local url="${GITHUB_API_BASE}${endpoint}"
    local headers="-H \"Authorization: token ${GITHUB_TOKEN}\""
    headers="$headers -H \"Accept: application/vnd.github.v3+json\""
    
    http_request "$method" "$url" "$data" "$headers"
}

# 检查GitHub连接
check_github_connection() {
    log_info "检查GitHub连接..."
    
    local response
    response=$(github_api_request "GET" "/user")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "GitHub连接失败"
        return 1
    fi
    
    local username
    username=$(echo "$response" | jq -r '.login // empty')
    
    if [[ -z "$username" ]]; then
        log_error "GitHub认证失败"
        return 1
    fi
    
    log_success "GitHub连接成功，用户: $username"
    return 0
}

# 检查仓库访问权限
check_repo_access() {
    log_info "检查仓库访问权限: $GITHUB_OWNER/$GITHUB_REPO"
    
    local response
    response=$(github_api_request "GET" "/repos/$GITHUB_OWNER/$GITHUB_REPO")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "仓库访问失败: $GITHUB_OWNER/$GITHUB_REPO"
        return 1
    fi
    
    local repo_name
    repo_name=$(echo "$response" | jq -r '.name // empty')
    
    if [[ -z "$repo_name" ]]; then
        log_error "仓库不存在或无访问权限"
        return 1
    fi
    
    log_success "仓库访问成功: $repo_name"
    return 0
}

# 创建测试数据
create_test_data() {
    local file_name="$1"
    local content="$2"
    
    log_info "创建测试数据: $file_name"
    
    local response
    response=$(github_api_request "PUT" "/repos/$GITHUB_OWNER/$GITHUB_REPO/contents/$GITHUB_PATH/$file_name" \
        "{\"message\":\"创建测试文件\",\"content\":\"$(echo "$content" | base64)\",\"branch\":\"$GITHUB_BRANCH\"}")
    
    local exit_code=$?
    if [[ $exit_code -ne 0 ]]; then
        log_error "创建测试数据失败"
        return 1
    fi
    
    log_success "测试数据创建成功"
    return 0
}

# 清理测试数据
cleanup_test_data() {
    if [[ "$SKIP_CLEANUP" == "true" ]]; then
        log_info "跳过测试数据清理"
        return 0
    fi
    
    log_info "清理测试数据..."
    
    local response
    response=$(github_api_request "GET" "/repos/$GITHUB_OWNER/$GITHUB_REPO/contents/$GITHUB_PATH")
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        log_warning "获取文件列表失败，跳过清理"
        return 0
    fi
    
    local files
    files=$(echo "$response" | jq -r '.[] | select(.name | startswith("test-") or endswith("-test.smm")) | .name')
    
    for file in $files; do
        log_info "删除测试文件: $file"
        github_api_request "DELETE" "/repos/$GITHUB_OWNER/$GITHUB_REPO/contents/$GITHUB_PATH/$file" \
            "{\"message\":\"删除测试文件\",\"sha\":\"$(echo "$response" | jq -r --arg file "$file" '.[] | select(.name == $file) | .sha')\",\"branch\":\"$GITHUB_BRANCH\"}" > /dev/null 2>&1
    done
    
    log_success "测试数据清理完成"
    return 0
}

# 等待服务启动
wait_for_service() {
    local url="$1"
    local max_attempts="${2:-30}"
    local delay="${3:-2}"
    
    log_info "等待服务启动: $url"
    
    for ((i=1; i<=max_attempts; i++)); do
        if curl -s -f "$url" > /dev/null 2>&1; then
            log_success "服务已启动"
            return 0
        fi
        
        log_info "等待服务启动... ($i/$max_attempts)"
        sleep "$delay"
    done
    
    log_error "服务启动超时"
    return 1
}

# 测试结果统计
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_TOTAL=0

# 测试用例函数
test_case() {
    local test_name="$1"
    local test_func="$2"
    
    log_info "执行测试用例: $test_name"
    ((TESTS_TOTAL++))
    
    if eval "$test_func"; then
        log_success "测试用例通过: $test_name"
        ((TESTS_PASSED++))
        return 0
    else
        log_error "测试用例失败: $test_name"
        ((TESTS_FAILED++))
        return 1
    fi
}

# 打印测试结果
print_test_results() {
    echo ""
    echo "==================== 测试结果 ===================="
    echo "总测试数: $TESTS_TOTAL"
    echo "通过数: $TESTS_PASSED"
    echo "失败数: $TESTS_FAILED"
    echo "通过率: $(( TESTS_PASSED * 100 / TESTS_TOTAL ))%"
    echo "================================================="
    
    if [[ $TESTS_FAILED -gt 0 ]]; then
        return 1
    fi
    
    return 0
}

# 信号处理函数
cleanup_on_exit() {
    log_info "执行清理操作..."
    cleanup_test_data
}

# 注册清理函数
trap cleanup_on_exit EXIT

# 初始化测试环境
init_test_env() {
    log_info "初始化测试环境..."
    
    # 创建日志目录
    mkdir -p "$(dirname "$LOG_FILE")"
    
    # 清空日志文件
    > "$LOG_FILE"
    
    # 检查依赖
    check_dependencies || exit 1
    
    log_success "测试环境初始化完成"
}

# 导出函数
export -f log_info log_success log_warning log_error
export -f load_config check_required_vars check_command check_dependencies
export -f http_request github_api_request check_github_connection check_repo_access
export -f create_test_data cleanup_test_data wait_for_service
export -f test_case print_test_results init_test_env