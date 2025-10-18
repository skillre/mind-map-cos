#!/bin/bash

# GitHub存储功能主测试脚本
# 支持按功能点单独触发和完整测试套件执行

# 脚本版本
VERSION="1.0.0"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 脚本目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/test-config.conf"
UTILS_FILE="$SCRIPT_DIR/test-utils.sh"

# 测试脚本文件
TEST_CONFIG="$SCRIPT_DIR/test-config.sh"
TEST_FILE_MANAGEMENT="$SCRIPT_DIR/test-file-management.sh"
TEST_AUTO_SAVE="$SCRIPT_DIR/test-auto-save.sh"
TEST_TOOLBAR="$SCRIPT_DIR/test-toolbar-integration.sh"
TEST_STORAGE_MODE="$SCRIPT_DIR/test-storage-mode.sh"

# 显示帮助信息
show_help() {
    echo -e "${CYAN}GitHub存储功能测试脚本 v$VERSION${NC}"
    echo ""
    echo "用法: $0 [选项] [测试模式]"
    echo ""
    echo "选项:"
    echo "  -h, --help          显示帮助信息"
    echo "  -v, --version       显示版本信息"
    echo "  -c, --config FILE   指定配置文件路径 (默认: $CONFIG_FILE)"
    echo "  -e, --env KEY=VAL   设置环境变量"
    echo "  -s, --skip-cleanup  跳过测试数据清理"
    echo "  -l, --log-level     设置日志级别 (DEBUG, INFO, WARN, ERROR)"
    echo "  -m, --mock          启用Mock服务模式"
    echo "  -d, --dry-run       试运行模式，不执行实际测试"
    echo ""
    echo "测试模式:"
    echo "  all                 运行所有测试套件 (默认)"
    echo "  config              运行GitHub存储配置测试 (FR-001)"
    echo "  file                运行文件管理测试 (FR-002)"
    echo "  autosave            运行实时保存功能测试 (FR-003)"
    echo "  toolbar             运行工具栏集成测试 (FR-004)"
    echo "  storage             运行存储模式切换测试 (FR-005)"
    echo ""
    echo "示例:"
    echo "  $0                          # 运行所有测试"
    echo "  $0 config                   # 只运行配置测试"
    echo "  $0 -e GITHUB_TOKEN=xxx file # 设置环境变量并运行文件管理测试"
    echo "  $0 -s -m all              # 启用Mock模式并跳过清理，运行所有测试"
    echo ""
    echo "环境变量:"
    echo "  GITHUB_TOKEN        GitHub Personal Access Token"
    echo "  GITHUB_OWNER        GitHub仓库所有者用户名"
    echo "  GITHUB_REPO         GitHub仓库名称"
    echo "  GITHUB_BRANCH       GitHub分支名称 (默认: main)"
    echo "  GITHUB_PATH         GitHub存储路径 (默认: mind-maps)"
    echo "  TEST_SERVER_HOST    测试服务器主机 (默认: localhost)"
    echo "  TEST_SERVER_PORT    测试服务器端口 (默认: 8080)"
    echo ""
}

# 显示版本信息
show_version() {
    echo -e "${CYAN}GitHub存储功能测试脚本 v$VERSION${NC}"
    echo "基于bash的模块化测试框架"
    echo "支持GitHub存储功能的全面测试"
}

# 解析命令行参数
parse_args() {
    local test_mode="all"
    local config_file="$CONFIG_FILE"
    local skip_cleanup=false
    local log_level="INFO"
    local enable_mock=false
    local dry_run=false
    local env_vars=()
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                return 1
                ;;
            -v|--version)
                show_version
                return 1
                ;;
            -c|--config)
                config_file="$2"
                shift 2
                ;;
            -e|--env)
                if [[ "$2" == *"="* ]]; then
                    env_vars+=("$2")
                else
                    echo -e "${RED}错误: 环境变量格式错误，应为 KEY=VALUE${NC}"
                    exit 1
                fi
                shift 2
                ;;
            -s|--skip-cleanup)
                skip_cleanup=true
                shift
                ;;
            -l|--log-level)
                log_level="$2"
                shift 2
                ;;
            -m|--mock)
                enable_mock=true
                shift
                ;;
            -d|--dry-run)
                dry_run=true
                shift
                ;;
            config|file|autosave|toolbar|storage|all)
                test_mode="$1"
                shift
                ;;
            *)
                echo -e "${RED}错误: 未知参数 '$1'${NC}"
                echo "使用 '$0 --help' 查看帮助信息"
                exit 1
                ;;
        esac
    done
    
    # 导出环境变量
    for env_var in "${env_vars[@]}"; do
        local key="${env_var%%=*}"
        local value="${env_var#*=}"
        export "$key"="$value"
        echo -e "${BLUE}设置环境变量: $key=${value:0:10}...${NC}"
    done
    
    # 设置测试模式环境变量
    export TEST_MODE="$test_mode"
    export SKIP_CLEANUP="$skip_cleanup"
    export LOG_LEVEL="$log_level"
    export ENABLE_MOCK="$enable_mock"
    
    echo "$test_mode|$config_file|$skip_cleanup|$log_level|$enable_mock|$dry_run"
}

# 检查依赖
check_dependencies() {
    echo -e "${BLUE}检查测试依赖...${NC}"
    
    local missing_deps=()
    
    # 检查bash版本（兼容性处理）
    if [[ -z "${BASH_VERSINFO[0]}" ]]; then
        echo -e "${YELLOW}警告: 无法检测bash版本，继续执行${NC}"
    elif [[ ${BASH_VERSINFO[0]} -lt 3 ]]; then
        echo -e "${RED}错误: 需要bash 3.0或更高版本，当前版本: ${BASH_VERSION}${NC}"
        return 1
    elif [[ ${BASH_VERSINFO[0]} -lt 4 ]]; then
        echo -e "${YELLOW}警告: 建议使用bash 4.0或更高版本，当前版本: ${BASH_VERSION}${NC}"
        echo -e "${YELLOW}部分功能可能受限，但基本测试仍可执行${NC}"
    fi
    
    # 检查必要命令
    local required_commands=("curl" "jq")
    for cmd in "${required_commands[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            missing_deps+=("$cmd")
        fi
    done
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo -e "${RED}错误: 缺少必要的依赖: ${missing_deps[*]}${NC}"
        echo -e "${YELLOW}请安装缺少的依赖后再运行测试${NC}"
        return 1
    fi
    
    echo -e "${GREEN}所有依赖检查通过${NC}"
    return 0
}

# 检查测试文件
check_test_files() {
    echo -e "${BLUE}检查测试文件...${NC}"
    
    local missing_files=()
    local test_files=("$UTILS_FILE" "$TEST_CONFIG" "$TEST_FILE_MANAGEMENT" "$TEST_AUTO_SAVE" "$TEST_TOOLBAR" "$TEST_STORAGE_MODE")
    
    for file in "${test_files[@]}"; do
        if [[ ! -f "$file" ]]; then
            missing_files+=("$file")
        fi
    done
    
    if [[ ${#missing_files[@]} -gt 0 ]]; then
        echo -e "${RED}错误: 缺少测试文件: ${missing_files[*]}${NC}"
        return 1
    fi
    
    # 检查文件权限
    for file in "${test_files[@]}"; do
        if [[ ! -r "$file" ]]; then
            echo -e "${RED}错误: 测试文件不可读: $file${NC}"
            return 1
        fi
        if [[ "$file" != "$UTILS_FILE" && ! -x "$file" ]]; then
            chmod +x "$file"
            echo -e "${YELLOW}设置执行权限: $file${NC}"
        fi
    done
    
    echo -e "${GREEN}所有测试文件检查通过${NC}"
    return 0
}

# 加载配置
load_test_config() {
    local config_file="$1"
    
    echo -e "${BLUE}加载测试配置: $config_file${NC}"
    
    if [[ ! -f "$config_file" ]]; then
        echo -e "${RED}错误: 配置文件不存在: $config_file${NC}"
        return 1
    fi
    
    # 加载配置文件
    source "$config_file"
    
    # 设置默认值
    export GITHUB_API_BASE="${GITHUB_API_BASE:-https://api.github.com}"
    export GITHUB_BRANCH="${GITHUB_BRANCH:-main}"
    export GITHUB_PATH="${GITHUB_PATH:-mind-maps}"
    export TEST_SERVER_HOST="${TEST_SERVER_HOST:-localhost}"
    export TEST_SERVER_PORT="${TEST_SERVER_PORT:-8080}"
    export TEST_SERVER_URL="http://${TEST_SERVER_HOST}:${TEST_SERVER_PORT}"
    export CURL_TIMEOUT="${CURL_TIMEOUT:-30}"
    export API_RETRY_COUNT="${API_RETRY_COUNT:-3}"
    export API_RETRY_DELAY="${API_RETRY_DELAY:-2}"
    export LOG_FILE="${LOG_FILE:-$SCRIPT_DIR/test.log}"
    export AUTO_SAVE_INTERVAL="${AUTO_SAVE_INTERVAL:-5000}"
    export AUTO_SAVE_TEST_DURATION="${AUTO_SAVE_TEST_DURATION:-10000}"
    
    echo -e "${GREEN}测试配置加载完成${NC}"
    return 0
}

# 显示测试配置
show_test_config() {
    echo -e "${CYAN}当前测试配置:${NC}"
    echo "  测试模式: $TEST_MODE"
    echo "  配置文件: $CONFIG_FILE"
    echo "  日志级别: $LOG_LEVEL"
    echo "  跳过清理: $SKIP_CLEANUP"
    echo "  Mock模式: $ENABLE_MOCK"
    echo "  测试服务器: $TEST_SERVER_URL"
    echo "  GitHub仓库: ${GITHUB_OWNER:-未设置}/${GITHUB_REPO:-未设置}"
    echo "  日志文件: $LOG_FILE"
    echo ""
}

# 运行指定测试套件
run_test_suite() {
    local test_mode="$1"
    local dry_run="$2"
    
    echo -e "${CYAN}开始运行测试套件: $test_mode${NC}"
    
    if [[ "$dry_run" == "true" ]]; then
        echo -e "${YELLOW}试运行模式: 不会执行实际测试${NC}"
        return 0
    fi
    
    local test_script=""
    local test_name=""
    
    case "$test_mode" in
        config)
            test_script="$TEST_CONFIG"
            test_name="GitHub存储配置测试 (FR-001)"
            ;;
        file)
            test_script="$TEST_FILE_MANAGEMENT"
            test_name="文件管理测试 (FR-002)"
            ;;
        autosave)
            test_script="$TEST_AUTO_SAVE"
            test_name="实时保存功能测试 (FR-003)"
            ;;
        toolbar)
            test_script="$TEST_TOOLBAR"
            test_name="工具栏集成测试 (FR-004)"
            ;;
        storage)
            test_script="$TEST_STORAGE_MODE"
            test_name="存储模式切换测试 (FR-005)"
            ;;
        all)
            echo -e "${BLUE}运行所有测试套件...${NC}"
            local overall_success=0
            
            # 依次运行各个测试套件
            for suite in config file autosave toolbar storage; do
                echo -e "${CYAN}========================================${NC}"
                if ! run_test_suite "$suite" false; then
                    overall_success=1
                fi
                echo -e "${CYAN}========================================${NC}"
            done
            
            if [[ $overall_success -eq 0 ]]; then
                echo -e "${GREEN}所有测试套件执行完成${NC}"
                return 0
            else
                echo -e "${RED}部分测试套件执行失败${NC}"
                return 1
            fi
            ;;
        *)
            echo -e "${RED}错误: 未知的测试模式: $test_mode${NC}"
            return 1
            ;;
    esac
    
    if [[ -n "$test_script" ]]; then
        echo -e "${CYAN}执行测试: $test_name${NC}"
        
        # 检查必要的环境变量
        if [[ "$test_mode" != "config" ]]; then
            if [[ -z "$GITHUB_TOKEN" || -z "$GITHUB_OWNER" || -z "$GITHUB_REPO" ]]; then
                echo -e "${YELLOW}警告: 缺少GitHub相关环境变量，$test_name 可能会跳过${NC}"
                echo -e "${YELLOW}请设置 GITHUB_TOKEN, GITHUB_OWNER, GITHUB_REPO 环境变量${NC}"
            fi
        fi
        
        # 执行测试脚本
        if bash "$test_script"; then
            echo -e "${GREEN}$test_name 执行成功${NC}"
            return 0
        else
            echo -e "${RED}$test_name 执行失败${NC}"
            return 1
        fi
    fi
    
    return 1
}

# 清理函数
cleanup() {
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        echo -e "${RED}测试执行失败，退出码: $exit_code${NC}"
    fi
    
    echo -e "${BLUE}测试执行完成${NC}"
    
    # 显示日志文件位置
    if [[ -f "$LOG_FILE" ]]; then
        echo -e "${CYAN}详细日志请查看: $LOG_FILE${NC}"
    fi
}

# 主函数
main() {
    # 解析命令行参数
    local parsed_result
    parsed_result=$(parse_args "$@")
    local parse_exit_code=$?
    
    # 如果解析失败或显示帮助/版本信息后退出，退出
    if [[ $parse_exit_code -ne 0 ]]; then
        exit $parse_exit_code
    fi
    
    # 解析返回的参数
    IFS='|' read -r test_mode config_file skip_cleanup log_level enable_mock dry_run <<< "$parsed_result"
    
    # 注册清理函数
    trap cleanup EXIT
    
    # 设置错误处理
    set -eo pipefail
    
    # 更新配置文件路径
    CONFIG_FILE="$config_file"
    
    # 显示标题
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}  GitHub存储功能测试脚本 v$VERSION${NC}"
    echo -e "${CYAN}========================================${NC}"
    echo ""
    
    # 检查依赖
    if ! check_dependencies; then
        exit 1
    fi
    
    # 检查测试文件
    if ! check_test_files; then
        exit 1
    fi
    
    # 加载配置
    if ! load_test_config "$CONFIG_FILE"; then
        exit 1
    fi
    
    # 显示测试配置
    show_test_config
    
    # 运行测试套件
    if run_test_suite "$test_mode" "$dry_run"; then
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}  测试执行成功!${NC}"
        echo -e "${GREEN}========================================${NC}"
        exit 0
    else
        echo -e "${RED}========================================${NC}"
        echo -e "${RED}  测试执行失败!${NC}"
        echo -e "${RED}========================================${NC}"
        exit 1
    fi
}

# 如果直接运行此脚本，则执行主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi