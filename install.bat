@echo off
REM ==========================================================
REM Rio Terminal 配置一键安装脚本（Windows）
REM
REM 功能：
REM   1. 自动检测 Rio 配置目录（优先 %RIO_CONFIG_HOME%，回退 %USERPROFILE%\AppData\Local\rio）
REM   2. 备份已有的 config.toml 与 themes\ 到带时间戳的 backup 目录
REM   3. 复制本仓库的 config.toml 与 themes\ 到目标目录
REM
REM 用法：
REM   install.bat                 安装配置
REM   install.bat /uninstall      还原最近一次备份
REM   install.bat /?              显示帮助
REM ==========================================================

setlocal EnableDelayedExpansion

REM ---------- 切换到脚本所在目录（仓库根目录） ----------
set "SCRIPT_DIR=%~dp0"
REM 去掉末尾的反斜杠
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
set "SOURCE_CONFIG=%SCRIPT_DIR%\config.toml"
set "SOURCE_THEMES_DIR=%SCRIPT_DIR%\themes"

REM ---------- 解析参数 ----------
set "MODE=install"
:parse_args
if "%~1"=="" goto :args_done
set "ARG=%~1"
if /I "!ARG!"=="/uninstall" (
    set "MODE=uninstall"
    shift
    goto :parse_args
)
if /I "!ARG!"=="/u" (
    set "MODE=uninstall"
    shift
    goto :parse_args
)
if /I "!ARG!"=="/?" goto :show_help
if /I "!ARG!"=="/help" goto :show_help
if /I "!ARG!"=="/h" goto :show_help
echo [WARN]  未知参数: !ARG! ^(已忽略^)
shift
goto :parse_args
:args_done

REM ---------- 校验源文件 ----------
if not exist "%SOURCE_CONFIG%" (
    call :die "未找到仓库内的 config.toml: %SOURCE_CONFIG%"
)
if not exist "%SOURCE_THEMES_DIR%\" (
    call :die "未找到仓库内的 themes 目录: %SOURCE_THEMES_DIR%"
)

REM ---------- 解析目标配置目录 ----------
call :resolve_target_dir TARGET_DIR

set "TARGET_CONFIG=%TARGET_DIR%\config.toml"
set "TARGET_THEMES_DIR=%TARGET_DIR%\themes"

call :info "仓库源目录 : %SCRIPT_DIR%"
call :info "目标配置目录: %TARGET_DIR%"

REM ---------- 主流程分发 ----------
if /I "!MODE!"=="uninstall" (
    call :do_uninstall
) else (
    call :do_install
)
goto :eof_end

REM ==========================================================
REM 子过程：解析目标配置目录
REM   输出变量名作为第 1 个参数传入
REM ==========================================================
:resolve_target_dir
REM 1. 优先 RIO_CONFIG_HOME
if defined RIO_CONFIG_HOME (
    set "%~1=%RIO_CONFIG_HOME%"
    goto :eof
)
REM 2. 回退 %USERPROFILE%\AppData\Local\rio
set "%~1=%USERPROFILE%\AppData\Local\rio"
goto :eof

REM ==========================================================
REM 子过程：备份
REM ==========================================================
:make_backup
set "NEED_BACKUP=0"
if exist "%TARGET_CONFIG%" set "NEED_BACKUP=1"
if exist "%TARGET_THEMES_DIR%\" set "NEED_BACKUP=1"
if "!NEED_BACKUP!"=="0" (
    call :info "目标目录无既有配置，跳过备份。"
    goto :eof
)

REM 生成时间戳 YYYYmmdd-HHMMSS
for /f "tokens=2 delims==" %%a in ('wmic OS Get localdatetime /value 2^>nul ^| find "="') do set "LDT=%%a"
if not defined LDT (
    REM wmic 在新版本 Windows 可能不可用，回退到 PowerShell
    for /f "usebackq delims=" %%p in (`powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd-HHmmss'"`) do set "TS=%%p"
) else (
    set "TS=!LDT:~0,8!-!LDT:~8,6!"
)
if not defined TS set "TS=unknown"

set "BACKUP_DIR=%TARGET_DIR%\backup-!TS!"
call :info "检测到既有配置，备份至: !BACKUP_DIR!"

if not exist "!BACKUP_DIR!\" mkdir "!BACKUP_DIR!"

if exist "%TARGET_CONFIG%" (
    copy /Y "%TARGET_CONFIG%" "!BACKUP_DIR!\config.toml" >nul 2>&1
)
if exist "%TARGET_THEMES_DIR%\" (
    REM 使用 xcopy 复制目录
    xcopy "%TARGET_THEMES_DIR%" "!BACKUP_DIR!\themes\" /E /I /Q /Y >nul 2>&1
)

call :success "备份完成: !BACKUP_DIR!"
goto :eof

REM ==========================================================
REM 子过程：查找最近一次备份目录
REM   结果存入 RECENT_BACKUP 变量
REM ==========================================================
:find_latest_backup
set "RECENT_BACKUP="
set "LATEST_TS="
if not exist "%TARGET_DIR%\" goto :eof
for /f "delims=" %%d in ('dir /B /AD "%TARGET_DIR%\backup-*" 2^>nul') do (
    set "DIR_NAME=%%d"
    set "DIR_TS=!DIR_NAME:backup-=!"
    REM 简单按字符串排序比较，取最大
    if not defined LATEST_TS (
        set "LATEST_TS=!DIR_TS!"
        set "RECENT_BACKUP=%TARGET_DIR%\%%d"
    ) else (
        if "!DIR_TS!" GTR "!LATEST_TS!" (
            set "LATEST_TS=!DIR_TS!"
            set "RECENT_BACKUP=%TARGET_DIR%\%%d"
        )
    )
)
goto :eof

REM ==========================================================
REM 子过程：卸载 / 还原
REM ==========================================================
:do_uninstall
call :info "进入卸载 / 还原流程..."
call :find_latest_backup
if not defined RECENT_BACKUP (
    call :die "未找到任何备份目录 ^(backup-*^)，无法还原。可手动删除当前配置让 Rio 使用默认配置。"
)
call :warn "将还原最近一次备份: !RECENT_BACKUP!"
call :warn "这会用备份内容覆盖当前的 config.toml 与 themes\。"
set /p "ANS=确认继续？[y/N]: "
if /I not "!ANS!"=="y" if /I not "!ANS!"=="yes" (
    call :info "已取消。"
    goto :eof_end
)

REM 移除当前配置
if exist "%TARGET_CONFIG%" del /F /Q "%TARGET_CONFIG%" >nul 2>&1
if exist "%TARGET_THEMES_DIR%\" rmdir /S /Q "%TARGET_THEMES_DIR%" >nul 2>&1

REM 从备份还原
if exist "!RECENT_BACKUP!\config.toml" (
    copy /Y "!RECENT_BACKUP!\config.toml" "%TARGET_CONFIG%" >nul 2>&1
)
if exist "!RECENT_BACKUP!\themes\" (
    xcopy "!RECENT_BACKUP!\themes\" "%TARGET_THEMES_DIR%\" /E /I /Q /Y >nul 2>&1
)

call :success "已从 !RECENT_BACKUP! 还原配置。"
call :info "备份目录保留在原位，可按需手动删除。"
goto :eof

REM ==========================================================
REM 子过程：安装
REM ==========================================================
:do_install
REM 确保目标目录存在
if not exist "%TARGET_DIR%\" mkdir "%TARGET_DIR%"

REM 备份
call :make_backup

REM 清理旧的目标项
call :info "清理目标位置的旧配置..."
if exist "%TARGET_CONFIG%" del /F /Q "%TARGET_CONFIG%" >nul 2>&1
if exist "%TARGET_THEMES_DIR%\" rmdir /S /Q "%TARGET_THEMES_DIR%" >nul 2>&1

REM 部署 config.toml（复制）
copy /Y "%SOURCE_CONFIG%" "%TARGET_CONFIG%" >nul 2>&1
if errorlevel 1 (
    call :die "复制 config.toml 失败，请检查目录权限: %TARGET_DIR%"
)
call :success "config.toml -> 已复制"

REM 部署 themes\（复制目录）
xcopy "%SOURCE_THEMES_DIR%" "%TARGET_THEMES_DIR%\" /E /I /Q /Y >nul 2>&1
if errorlevel 1 (
    call :die "复制 themes 目录失败，请检查目录权限: %TARGET_DIR%"
)
call :success "themes\   -> 已复制"

REM 最终校验
if exist "%TARGET_CONFIG%" if exist "%TARGET_THEMES_DIR%\" (
    echo.
    call :success "============================================"
    call :success " Rio 配置安装完成！"
    call :success "============================================"
    call :info "配置文件: %TARGET_CONFIG%"
    call :info "主题目录: %TARGET_THEMES_DIR%"
    echo.
    call :info "部署方式: 复制（升级配置需重新运行本脚本）"
    call :info "提示: Rio 支持热重载，保存配置后自动生效。"
) else (
    call :die "部署后校验失败，请检查目录权限: %TARGET_DIR%"
)
goto :eof

REM ==========================================================
REM 子过程：帮助
REM ==========================================================
:show_help
echo Rio Terminal 配置安装脚本 ^(Windows^)
echo.
echo 用法:
echo   install.bat                安装配置
echo   install.bat /uninstall     还原最近一次备份
echo   install.bat /?             显示帮助
goto :eof_end

REM ==========================================================
REM 子过程：日志输出
REM ==========================================================
:info
echo [INFO]  %~1
goto :eof
:success
echo [ OK ]  %~1
goto :eof
:warn
echo [WARN]  %~1
goto :eof
:error
echo [ERR ]  %~1 1>&2
goto :eof
:die
echo [ERR ]  %~1 1>&2
goto :eof_end

REM ==========================================================
:err_errorlevel
exit /b 1

REM ---------- 正常退出 ----------
:eof_end
if /I "!MODE!"=="uninstall" (
    REM 卸载流程内部已处理
    exit /b 0
)
exit /b 0
