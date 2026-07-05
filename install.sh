#!/usr/bin/env bash
# ==========================================================
# Rio Terminal 配置一键安装脚本（Linux / macOS）
#
# 功能：
#   1. 自动检测 Rio 配置目录（优先 $RIO_CONFIG_HOME，回退 ~/.config/rio）
#   2. 备份已有的 config.toml 与 themes/ 到带时间戳的 backup 目录
#   3. 创建软链接（不支持时回退为复制）部署本仓库的配置与主题
#
# 用法：
#   chmod +x install.sh
#   ./install.sh            # 安装（软链接优先）
#   ./install.sh --copy     # 强制使用复制方式
#   ./install.sh --uninstall# 还原最近一次备份
# ==========================================================

set -euo pipefail

# ---------- 颜色输出 ----------
if [[ -t 1 ]]; then
    COLOR_RESET=$'\033[0m'
    COLOR_RED=$'\033[31m'
    COLOR_GREEN=$'\033[32m'
    COLOR_YELLOW=$'\033[33m'
    COLOR_BLUE=$'\033[34m'
    COLOR_CYAN=$'\033[36m'
else
    COLOR_RESET=""; COLOR_RED=""; COLOR_GREEN=""; COLOR_YELLOW=""; COLOR_BLUE=""; COLOR_CYAN=""
fi

info()    { printf "%s[INFO]%s  %s\n"  "$COLOR_CYAN"   "$COLOR_RESET" "$*"; }
success() { printf "%s[ OK ]%s  %s\n"  "$COLOR_GREEN"  "$COLOR_RESET" "$*"; }
warn()    { printf "%s[WARN]%s  %s\n"  "$COLOR_YELLOW" "$COLOR_RESET" "$*"; }
error()   { printf "%s[ERR ]%s  %s\n"  "$COLOR_RED"    "$COLOR_RESET" "$*" >&2; }
die()     { error "$*"; exit 1; }

# ---------- 解析参数 ----------
MODE="install"        # install | uninstall
FORCE_COPY=false
for arg in "$@"; do
    case "$arg" in
        --copy)        FORCE_COPY=true ;;
        --uninstall)   MODE="uninstall" ;;
        -h|--help)
            cat <<EOF
Rio Terminal 配置安装脚本

用法:
  ./install.sh                安装配置（优先创建软链接）
  ./install.sh --copy         强制以复制方式安装
  ./install.sh --uninstall    还原最近一次备份
  ./install.sh -h|--help      显示帮助
EOF
            exit 0
            ;;
        *)
            warn "未知参数: $arg（已忽略）"
            ;;
    esac
done

# ---------- 定位仓库目录 ----------
# 脚本所在目录即为仓库根目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_CONFIG="$SCRIPT_DIR/config.toml"
SOURCE_THEMES_DIR="$SCRIPT_DIR/themes"

[[ -f "$SOURCE_CONFIG" ]] || die "未找到仓库内的 config.toml: $SOURCE_CONFIG"
[[ -d "$SOURCE_THEMES_DIR" ]] || die "未找到仓库内的 themes 目录: $SOURCE_THEMES_DIR"

# ---------- 解析目标配置目录 ----------
resolve_target_dir() {
    # 1. 优先 RIO_CONFIG_HOME
    if [[ -n "${RIO_CONFIG_HOME:-}" ]]; then
        printf '%s' "$RIO_CONFIG_HOME"
        return
    fi
    # 2. Linux: XDG_CONFIG_HOME
    if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
        printf '%s/rio' "$XDG_CONFIG_HOME"
        return
    fi
    # 3. 回退 ~/.config/rio
    printf '%s/.config/rio' "$HOME"
}

TARGET_DIR="$(resolve_target_dir)"
TARGET_CONFIG="$TARGET_DIR/config.toml"
TARGET_THEMES_DIR="$TARGET_DIR/themes"

info "仓库源目录 : $SCRIPT_DIR"
info "目标配置目录: $TARGET_DIR"

# ---------- 卸载流程 ----------
do_uninstall() {
    info "进入卸载 / 还原流程..."
    local latest_backup
    latest_backup="$(find "$TARGET_DIR" -maxdepth 1 -type d -name 'backup-*' 2>/dev/null | sort -r | head -n 1 || true)"

    if [[ -z "$latest_backup" ]]; then
        die "未找到任何备份目录 ($TARGET_DIR/backup-*)，无法还原。可手动删除当前配置后让 Rio 使用默认配置。"
    fi

    warn "将还原最近一次备份: $latest_backup"
    warn "这会用备份内容覆盖当前的 config.toml 与 themes/。"
    read -r -p "确认继续？[y/N] " ans
    case "${ans:-}" in
        y|Y|yes|YES) ;;
        *) info "已取消。"; exit 0 ;;
    esac

    # 移除当前配置
    [[ -e "$TARGET_CONFIG" ]]      && rm -f "$TARGET_CONFIG"
    [[ -L "$TARGET_CONFIG" ]]      && rm -f "$TARGET_CONFIG"
    [[ -d "$TARGET_THEMES_DIR" ]]  && rm -rf "$TARGET_THEMES_DIR"

    # 从备份还原
    if [[ -e "$latest_backup/config.toml" ]]; then
        cp -f "$latest_backup/config.toml" "$TARGET_CONFIG"
    fi
    if [[ -d "$latest_backup/themes" ]]; then
        cp -Rf "$latest_backup/themes" "$TARGET_THEMES_DIR"
    fi

    success "已从 $latest_backup 还原配置。"
    info "备份目录保留在原位，可按需手动删除。"
}

# ---------- 备份逻辑 ----------
make_backup() {
    local need_backup=false
    if [[ -e "$TARGET_CONFIG" || -L "$TARGET_CONFIG" ]]; then need_backup=true; fi
    if [[ -d "$TARGET_THEMES_DIR" ]]; then need_backup=true; fi

    if ! $need_backup; then
        info "目标目录无既有配置，跳过备份。"
        return 0
    fi

    local ts backup_dir
    ts="$(date +%Y%m%d-%H%M%S)"
    backup_dir="$TARGET_DIR/backup-$ts"
    info "检测到既有配置，备份至: $backup_dir"

    mkdir -p "$backup_dir"

    # 备份 config（解引用软链接，复制实际文件）
    if [[ -L "$TARGET_CONFIG" ]]; then
        warn "当前 config.toml 为软链接，将备份其指向的真实文件。"
        cp -fL "$TARGET_CONFIG" "$backup_dir/config.toml" 2>/dev/null || \
            warn "软链接目标已失效，仅记录链接信息。"
    elif [[ -e "$TARGET_CONFIG" ]]; then
        cp -f "$TARGET_CONFIG" "$backup_dir/config.toml"
    fi

    # 备份 themes
    if [[ -d "$TARGET_THEMES_DIR" ]]; then
        cp -Rf "$TARGET_THEMES_DIR" "$backup_dir/themes"
    fi

    success "备份完成: $backup_dir"
}

# ---------- 安装流程 ----------
do_install() {
    # 确保目标目录存在
    mkdir -p "$TARGET_DIR"

    # 备份
    make_backup

    # 清理旧的目标项（可能是文件/目录/软链接）
    info "清理目标位置的旧配置..."
    [[ -e "$TARGET_CONFIG" || -L "$TARGET_CONFIG" ]] && rm -f "$TARGET_CONFIG"
    if [[ -d "$TARGET_THEMES_DIR" || -L "$TARGET_THEMES_DIR" ]]; then
        rm -rf "$TARGET_THEMES_DIR"
    fi

    # 选择部署方式：软链接优先，--copy 或不支持时回退复制
    link_available=true
    if $FORCE_COPY; then
        link_available=false
        info "用户指定 --copy，使用复制方式部署。"
    else
        # 检测 ln -s 是否可用（绝大多数 *nix 均支持）
        if ! command -v ln >/dev/null 2>&1; then
            link_available=false
            warn "未找到 ln 命令，回退为复制方式。"
        fi
    fi

    # 部署 config.toml
    if $link_available; then
        if ln -s "$SOURCE_CONFIG" "$TARGET_CONFIG" 2>/dev/null; then
            success "config.toml -> 软链接已创建"
        else
            warn "创建 config 软链接失败，回退为复制。"
            cp -f "$SOURCE_CONFIG" "$TARGET_CONFIG"
            success "config.toml -> 已复制"
        fi
    else
        cp -f "$SOURCE_CONFIG" "$TARGET_CONFIG"
        success "config.toml -> 已复制"
    fi

    # 部署 themes/
    if $link_available; then
        if ln -s "$SOURCE_THEMES_DIR" "$TARGET_THEMES_DIR" 2>/dev/null; then
            success "themes/   -> 软链接已创建"
        else
            warn "创建 themes 软链接失败，回退为复制。"
            cp -Rf "$SOURCE_THEMES_DIR" "$TARGET_THEMES_DIR"
            success "themes/   -> 已复制"
        fi
    else
        cp -Rf "$SOURCE_THEMES_DIR" "$TARGET_THEMES_DIR"
        success "themes/   -> 已复制"
    fi

    # 最终校验
    if [[ -f "$TARGET_CONFIG" && -d "$TARGET_THEMES_DIR" ]]; then
        echo
        success "============================================"
        success " Rio 配置安装完成！"
        success "============================================"
        info "配置文件: $TARGET_CONFIG"
        info "主题目录: $TARGET_THEMES_DIR"
        echo
        if $link_available && ! $FORCE_COPY; then
            info "部署方式: 软链接（编辑本仓库文件即可实时生效）"
            info "         升级配置只需 git pull，无需重新运行脚本。"
        else
            info "部署方式: 复制（升级配置需重新运行本脚本）"
        fi
        echo
        info "提示: Rio 支持热重载，保存配置后自动生效。"
    else
        die "部署后校验失败，请检查目录权限: $TARGET_DIR"
    fi
}

# ---------- 主入口 ----------
case "$MODE" in
    install)   do_install ;;
    uninstall) do_uninstall ;;
    *)         die "未知模式: $MODE" ;;
esac

exit 0
