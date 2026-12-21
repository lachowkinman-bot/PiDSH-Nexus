#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::fs;
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::{Manager, RunEvent, WebviewUrl, WebviewWindowBuilder, WindowEvent};

#[cfg(windows)]
use std::os::windows::process::CommandExt;

#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x0800_0000;
const UNHEALTHY_CHECK_LIMIT: u8 = 5;

#[derive(Debug, Clone, serde::Deserialize)]
struct RuntimeEngineLock {
    #[serde(rename = "version")]
    version: String,
    #[serde(rename = "tarball")]
    tarball: String,
}

#[derive(Debug, Clone, serde::Deserialize)]
struct RuntimeNodeLock {
    #[serde(rename = "version")]
    version: String,
    #[serde(rename = "directory")]
    directory: String,
}

#[derive(Debug, Clone, serde::Deserialize)]
struct RuntimeToolchainLock {
    node: RuntimeNodeLock,
}

#[derive(Debug, Clone, serde::Deserialize)]
struct RuntimeLockFile {
    engine: RuntimeEngineLock,
    toolchain: RuntimeToolchainLock,
}

fn runtime_lock(root: &Path) -> Result<RuntimeLockFile, String> {
    let path = root.join("manifests/runtime-upgrade.lock.json");
    let text = fs::read_to_string(&path)
        .map_err(|error| format!("无法读取运行时锁 {}：{error}", path.display()))?;
    serde_json::from_str(&text)
        .map_err(|error| format!("运行时锁格式非法 {}：{error}", path.display()))
}

fn runtime_node_dir(root: &Path) -> Result<PathBuf, String> {
    Ok(root.join(&runtime_lock(root)?.toolchain.node.directory))
}

fn runtime_node_exe(root: &Path) -> Result<PathBuf, String> {
    let node = runtime_node_dir(root)?.join("node.exe");
    if !node.is_file() {
        return Err(format!("缺少锁定 Node 便携运行时：{}", node.display()));
    }
    Ok(node)
}

fn package_version(entry: &Path) -> Option<String> {
    let manifest = entry.parent()?.parent()?.join("package.json");
    let text = fs::read_to_string(manifest).ok()?;
    let value: serde_json::Value = serde_json::from_str(&text).ok()?;
    value.get("version").and_then(|item| item.as_str()).map(str::to_string)
}
struct ServerState {
    child: Mutex<Option<Child>>,
    port: Mutex<u16>,
    exiting: AtomicBool,
    supervision_stopped: AtomicBool,
    attempts: Mutex<Vec<serde_json::Value>>,
    last_exit: Mutex<Option<serde_json::Value>>,
    started_at: Mutex<String>,
    unhealthy_checks: AtomicU8,
}

fn app_root() -> Result<PathBuf, String> {
    if cfg!(debug_assertions) {
        return PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .map(Path::to_path_buf)
            .ok_or_else(|| "无法定位项目根目录".to_string());
    }
    let exe = std::env::current_exe().map_err(|e| format!("无法定位可执行文件：{e}"))?;
    for candidate in exe.ancestors().filter_map(Path::parent) {
        if candidate.join("workbench-ui-plugin").is_dir() && candidate.join("offline/node").is_dir() {
            return Ok(candidate.to_path_buf());
        }
    }
    exe.parent()
        .map(Path::to_path_buf)
        .ok_or_else(|| "无法定位应用安装目录".to_string())
}

fn node_and_dsh(root: &Path) -> Result<(PathBuf, PathBuf), String> {
    let lock = runtime_lock(root)?;
    let node_root = runtime_node_dir(root)?;
    let node = node_root.join("node.exe");
    if !node.is_file() {
        return Err(format!("缺少锁定 Node {}：{}", lock.toolchain.node.version, node.display()));
    }
    // Profile 内引擎优先，且版本必须与 manifests/runtime-upgrade.lock.json 完全一致。
    let candidates = [
        root.join(".dsh-home/profiles/web/node_modules/@deepseek-ai/dsh/lib/bin.js"),
        node_root.join("node_modules/@deepseek-ai/dsh/lib/bin.js"),
    ];
    for dsh in candidates {
        if dsh.is_file() && package_version(&dsh).as_deref() == Some(lock.engine.version.as_str()) {
            return Ok((node, dsh));
        }
    }
    Err(format!("缺少 DSH {} 入口；runtime-web.zip 未解压或版本与锁不一致", lock.engine.version))
}

fn read_build_id(marker: &Path) -> Option<String> {
    fs::read_to_string(marker)
        .ok()
        .and_then(|value| serde_json::from_str::<serde_json::Value>(&value).ok())
        .and_then(|value| {
            value
                .get("build_id")
                .and_then(|item| item.as_str())
                .map(str::to_string)
        })
}

fn profile_missing_dependencies(root: &Path, profile: &Path) -> Vec<String> {
    let manifest_path = root.join("manifests/runtime-web.package.json");
    let live_path = profile.join("package.json");
    let read_json = |path: &Path| -> Option<serde_json::Value> {
        fs::read_to_string(path)
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
    };
    let Some(expected) = read_json(&manifest_path) else {
        return vec!["__runtime-manifest-invalid__".to_string()];
    };
    let Some(live) = read_json(&live_path) else {
        return vec!["__profile-package-invalid__".to_string()];
    };
    let Some(expected_deps) = expected.get("dependencies").and_then(|value| value.as_object()) else {
        return vec!["__runtime-dependencies-invalid__".to_string()];
    };
    let Some(live_deps) = live.get("dependencies").and_then(|value| value.as_object()) else {
        return vec!["__profile-dependencies-invalid__".to_string()];
    };

    let mut missing: Vec<String> = expected_deps
        .keys()
        .filter(|name| live_deps.contains_key(name.as_str()))
        .filter(|name| {
            let mut package_json = profile.join("node_modules");
            for part in name.split('/') {
                package_json.push(part);
            }
            package_json.push("package.json");
            !package_json.is_file()
        })
        .cloned()
        .collect();
    let compatibility = profile.join("compatibility.json");
    if compatibility.is_file() && read_json(&compatibility).is_none() {
        missing.push("__profile-compatibility-invalid__".to_string());
    }
    missing
}

fn repair_profile_patch(root: &Path) -> Result<(), String> {
    let profile = root.join(".dsh-home/profiles/web");
    if !profile.join("package.json").is_file() {
        return Ok(());
    }
    let node = runtime_node_exe(root)?;
    let script = root.join("scripts/repair-profile-patch.mjs");
    let factory = root.join("templates/runtime/cordis.patch.yml");
    if !node.is_file() || !script.is_file() || !factory.is_file() {
        return Ok(());
    }
    let mut command = Command::new(node);
    command
        .arg(script)
        .arg("--profile")
        .arg(profile)
        .arg("--factory")
        .arg(factory)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    let output = command
        .output()
        .map_err(|error| format!("无法执行 profile overlay 健康检查：{error}"))?;
    if !output.status.success() {
        let detail = String::from_utf8_lossy(&output.stderr);
        return Err(format!(
            "profile overlay 健康检查失败 exit={}：{}",
            output.status.code().unwrap_or(-1),
            detail.trim()
        ));
    }
    let detail = String::from_utf8_lossy(&output.stdout);
    if !detail.trim().is_empty() {
        eprintln!("[universal-workbench] profile overlay: {}", detail.trim());
    }
    Ok(())
}

fn repair_profile_plugins(root: &Path) -> Result<(), String> {
    let profile = root.join(".dsh-home/profiles/web");
    if !profile.join("package.json").is_file() {
        return Ok(());
    }
    let node = runtime_node_exe(root)?;
    let script = root.join("scripts/repair-profile-plugins.mjs");
    if !node.is_file() || !script.is_file() {
        return Err(format!(
            "插件兼容修复文件缺失：node={} script={}",
            node.display(),
            script.display()
        ));
    }
    let mut command = Command::new(node);
    command
        .arg(script)
        .arg("--root")
        .arg(root)
        .arg("--profile")
        .arg(profile)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    let output = command
        .output()
        .map_err(|error| format!("无法执行插件兼容修复：{error}"))?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let stderr = String::from_utf8_lossy(&output.stderr);
    if !stdout.trim().is_empty() {
        eprintln!("[universal-workbench] {}", stdout.trim());
    }
    if !output.status.success() {
        return Err(format!(
            "插件兼容修复失败 exit={}：{}",
            output.status.code().unwrap_or(-1),
            stderr.trim()
        ));
    }
    if !stderr.trim().is_empty() {
        eprintln!("[universal-workbench] {}", stderr.trim());
    }
    Ok(())
}

fn repair_pnpm_state(root: &Path) -> Result<(), String> {
    let dsh_home = root.join(".dsh-home");
    let profile = dsh_home.join("profiles/web");
    if !profile.join("package.json").is_file() {
        return Ok(());
    }

    let npmrc = profile.join(".npmrc");
    let existing = fs::read_to_string(&npmrc).unwrap_or_default();
    let mut lines: Vec<String> = existing
        .lines()
        .filter(|line| !line.trim_start().starts_with("store-dir="))
        .map(str::to_string)
        .collect();
    lines.push("store-dir=../../.pnpm-store".to_string());
    fs::write(&npmrc, format!("{}\n", lines.join("\n")))
        .map_err(|error| format!("无法写入 .npmrc：{error}"))?;

    let modules_path = profile.join("node_modules/.modules.yaml");
    let text = fs::read_to_string(&modules_path)
        .map_err(|error| format!("无法读取 pnpm 状态：{error}"))?;
    let mut state: serde_json::Value = serde_json::from_str(&text)
        .map_err(|error| format!("pnpm 状态不是合法 JSON：{error}"))?;
    if state.get("nodeLinker").and_then(|value| value.as_str()) != Some("hoisted") {
        return Err("pnpm nodeLinker 不是 hoisted".to_string());
    }
    state["storeDir"] = serde_json::Value::String(
        dsh_home
            .join(".pnpm-store/v10")
            .to_string_lossy()
            .into_owned(),
    );
    state["virtualStoreDir"] = serde_json::Value::String(
        profile
            .join("node_modules/.pnpm")
            .to_string_lossy()
            .into_owned(),
    );
    fs::write(
        &modules_path,
        serde_json::to_string_pretty(&state)
            .map_err(|error| format!("序列化 pnpm 状态失败：{error}"))?,
    )
    .map_err(|error| format!("无法写入 pnpm 状态：{error}"))
}

fn runtime_profile_ready(root: &Path) -> bool {
    let Ok(lock) = runtime_lock(root) else {
        return false;
    };
    let profile = root.join(".dsh-home/profiles/web");
    let entry = profile.join("node_modules/@deepseek-ai/dsh/lib/bin.js");
    entry.is_file()
        && package_version(&entry).as_deref() == Some(lock.engine.version.as_str())
        && profile
            .join("node_modules/@deepseek-ai/dsh-app-boot/lib/index.js")
            .is_file()
}

fn remove_incomplete_runtime_packages(profile: &Path) -> Result<(), String> {
    for (dir, entry) in [
        (
            profile.join("node_modules/@deepseek-ai/dsh"),
            profile.join("node_modules/@deepseek-ai/dsh/lib/bin.js"),
        ),
        (
            profile.join("node_modules/@deepseek-ai/dsh-app-boot"),
            profile.join("node_modules/@deepseek-ai/dsh-app-boot/lib/index.js"),
        ),
    ] {
        if dir.is_dir() && !entry.is_file() {
            fs::remove_dir_all(&dir)
                .map_err(|error| format!("无法移除不完整运行时包 {}：{error}", dir.display()))?;
        }
    }
    Ok(())
}

fn plugin_operation_active(root: &Path) -> bool {
    let record = root.join(".dsh-home/profiles/web/.plugin-manager/run.json");
    let Ok(metadata) = fs::metadata(record) else {
        return false;
    };
    metadata
        .modified()
        .ok()
        .and_then(|time| time.elapsed().ok())
        .map(|age| age < Duration::from_secs(600))
        .unwrap_or(false)
}

fn repair_profile_dependencies(root: &Path) -> Result<(), String> {
    let dsh_home = root.join(".dsh-home");
    let profile = dsh_home.join("profiles/web");
    let portable = runtime_node_dir(root)?;
    let node = portable.join("node.exe");
    let pnpm = portable.join("node_modules/pnpm/bin/pnpm.cjs");
    if !pnpm.is_file() {
        return Err(format!("缺少随包 pnpm：{}", pnpm.display()));
    }
    repair_pnpm_state(root)?;
    remove_incomplete_runtime_packages(&profile)?;
    let logs = dsh_home.join("logs");
    fs::create_dir_all(&logs).map_err(|error| format!("无法创建修复日志目录：{error}"))?;
    let log_path = logs.join("profile-repair.log");
    let stdout = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(&log_path)
        .map_err(|error| format!("无法打开依赖修复日志：{error}"))?;
    let stderr = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(&log_path)
        .map_err(|error| format!("无法打开依赖修复错误日志：{error}"))?;
    let mut path_entries = vec![portable];
    if let Some(existing) = std::env::var_os("PATH") {
        path_entries.extend(std::env::split_paths(&existing));
    }
    let child_path = std::env::join_paths(path_entries)
        .map_err(|error| format!("无法构造依赖修复 PATH：{error}"))?;
    let store_dir = dsh_home.join(".pnpm-store/v10");
    let mut command = Command::new(&node);
    command
        .arg(&pnpm)
        .args([
            "install",
            "--prod",
            "--ignore-scripts",
            "--no-frozen-lockfile",
            "--prefer-offline",
            "--config.node-linker=hoisted",
            "--config.auto-install-peers=false",
            "--config.strict-peer-dependencies=false",
        ])
        .arg(format!("--config.store-dir={}", store_dir.display()))
        .current_dir(&profile)
        .env("PATH", child_path)
        .env("DSH_HOME", &dsh_home)
        .env("UNIVERSAL_WORKBENCH_ROOT", root)
        // pnpm refuses to replace an existing node_modules tree without a TTY
        // unless CI mode is explicit (ERR_PNPM_ABORTED_REMOVE_MODULES_DIR_NO_TTY).
        .env("CI", "true")
        .stdin(Stdio::null())
        .stdout(Stdio::from(stdout))
        .stderr(Stdio::from(stderr));
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    let status = command
        .status()
        .map_err(|error| format!("无法执行依赖修复：{error}"))?;
    if !status.success() {
        return Err(format!(
            "依赖修复失败 exit={}，详见 {}",
            status.code().unwrap_or(-1),
            log_path.display()
        ));
    }
    repair_pnpm_state(root)?;
    if runtime_profile_ready(root) {
        Ok(())
    } else {
        Err("依赖修复完成但 DSH 入口仍缺失".to_string())
    }
}

fn ensure_directory_junction(
    source: &Path,
    destination: &Path,
    label: &str,
) -> Result<(), String> {
    if !source.is_dir() {
        return Err(format!("缺少{label}源目录：{}", source.display()));
    }
    if let Some(parent) = destination.parent() {
        fs::create_dir_all(parent)
            .map_err(|error| format!("无法创建{label}父目录：{error}"))?;
    }
    let source_real = fs::canonicalize(&source).ok();
    let destination_real = fs::canonicalize(&destination).ok();
    if source_real.is_some() && source_real == destination_real {
        return Ok(());
    }
    if fs::symlink_metadata(&destination).is_ok() {
        let name = destination
            .file_name()
            .and_then(|value| value.to_str())
            .unwrap_or("directory");
        let backup = destination.with_file_name(format!("{name}.pre-link-{}", utc_stamp()));
        fs::rename(&destination, &backup)
            .map_err(|error| format!("无法保留旧{label}目录：{error}"))?;
    }
    let quote = |value: &Path| value.to_string_lossy().replace('\'', "''");
    let script = format!(
        "$ErrorActionPreference='Stop'; New-Item -ItemType Junction -Path '{}' -Target '{}' | Out-Null",
        quote(&destination),
        quote(&source)
    );
    let mut command = Command::new("powershell.exe");
    command
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command"])
        .arg(script)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::piped());
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    let output = command
        .output()
        .map_err(|error| format!("无法创建{label} junction：{error}"))?;
    let created = fs::canonicalize(&destination).ok();
    if !output.status.success() || source_real.is_none() || created != source_real {
        return Err(format!(
            "{label} junction 创建失败 exit={}：{}",
            output.status.code().unwrap_or(-1),
            String::from_utf8_lossy(&output.stderr).trim()
        ));
    }
    Ok(())
}

fn relink_workbench_plugin(root: &Path) -> Result<(), String> {
    let dsh_home = root.join(".dsh-home");
    let plugin = root.join("workbench-ui-plugin");
    let offline = dsh_home.join("offline");
    let lock = runtime_lock(root)?;
    let engine_name = Path::new(&lock.engine.tarball)
        .file_name()
        .and_then(|value| value.to_str())
        .ok_or_else(|| "运行时锁的 DSH tarball 文件名非法".to_string())?;
    if !offline.join("engines").join(engine_name).is_file() {
        ensure_directory_junction(&root.join("offline"), &offline, "offline 资源")?;
    }
    ensure_directory_junction(
        &plugin,
        &dsh_home.join("workbench-ui-plugin"),
        "workbench-ui-plugin 资源",
    )?;
    let profile = dsh_home.join("profiles/web");
    if !profile.join("package.json").is_file() {
        return Ok(());
    }
    ensure_directory_junction(
        &plugin,
        &profile.join("node_modules/@workbench/client-ui"),
        "profile 工作台插件",
    )
}

/// UTC 时间戳（yyyyMMdd-HHmmss），仅用于把旧 profile 备份成唯一目录名。
fn utc_stamp() -> String {
    let secs = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|value| value.as_secs())
        .unwrap_or(0);
    let days = (secs / 86_400) as i64;
    let rest = secs % 86_400;
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = if m <= 2 { y + 1 } else { y };
    format!(
        "{year:04}{m:02}{d:02}-{:02}{:02}{:02}",
        rest / 3600,
        (rest % 3600) / 60,
        rest % 60
    )
}

/// ISO8601 UTC 时间戳（机器可读标记使用）。
fn iso_utc() -> String {
    let secs = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|value| value.as_secs())
        .unwrap_or(0);
    let days = (secs / 86_400) as i64;
    let rest = secs % 86_400;
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = if m <= 2 { y + 1 } else { y };
    format!(
        "{year:04}-{m:02}-{d:02}T{:02}:{:02}:{:02}Z",
        rest / 3600,
        (rest % 3600) / 60,
        rest % 60
    )
}

fn unix_secs() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|value| value.as_secs())
        .unwrap_or(0)
}

fn dsh_logs_dir(root: &Path) -> PathBuf {
    root.join(".dsh-home/logs")
}

/// Windows 上按进程树终止：node 下可能还有 pnpm / 插件子进程，
/// 只 kill 顶层会在应用退出后遗留孤儿进程（历史 exit=5 根因）。
fn kill_tree(child: &mut Child) {
    let pid = child.id();
    #[cfg(windows)]
    {
        let _ = Command::new("taskkill")
            .args(["/PID", &pid.to_string(), "/T", "/F"])
            .creation_flags(CREATE_NO_WINDOW)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }
    let _ = child.kill();
    let _ = child.wait();
}

fn append_line(path: &Path, line: &str) {
    if let Ok(mut file) = fs::OpenOptions::new().create(true).append(true).open(path) {
        let _ = writeln!(file, "{line}");
    }
}

/// 写运行时标记（供插件 `/workbench/api/runtime-status` 读取；位置在 DSH 日志目录）。
fn write_marker(root: &Path, state: &ServerState, exhausted: bool) {
    let logs = dsh_logs_dir(root);
    let _ = fs::create_dir_all(&logs);
    let port = *state.port.lock().expect("server mutex poisoned");
    let pid = state
        .child
        .lock()
        .expect("server mutex poisoned")
        .as_ref()
        .map(|child| child.id());
    let attempts = state.attempts.lock().expect("server mutex poisoned").clone();
    let last_exit = state.last_exit.lock().expect("server mutex poisoned").clone();
    let started_at = state.started_at.lock().expect("server mutex poisoned").clone();
    let marker = serde_json::json!({
        "schema": "pids-nexus/server-runtime/v1",
        "port": port,
        "pid": pid,
        "started_at": started_at,
        "last_exit": last_exit,
        "attempts": attempts,
        "exhausted": exhausted,
        "updated_at": iso_utc(),
    });
    let _ = fs::write(
        logs.join("server-runtime.json"),
        serde_json::to_string_pretty(&marker).unwrap_or_default(),
    );
}

/// 把出厂 patch（预览版说明预置确认）合并进用户已有 patch：
/// - 用户没有该条目：追加出厂条目；
/// - 用户已有旧版本值：按出厂值做行级 upsert（上游通知版本升级后旧值会让弹窗重复出现）。
fn merge_preset_patch(live: &Path, preset_text: &str) -> Result<(), String> {
    let existing = fs::read_to_string(live).unwrap_or_default();
    let preset_line = preset_text
        .lines()
        .find(|line| line.trim_start().starts_with("welcomeNoticeVersion:"))
        .map(|line| line.trim().to_string());
    if existing.contains("welcomeNoticeVersion") {
        if let Some(line) = preset_line {
            let mut changed = false;
            let updated: Vec<String> = existing
                .lines()
                .map(|current| {
                    if current.contains("welcomeNoticeVersion") {
                        changed = true;
                        line.clone()
                    } else {
                        current.to_string()
                    }
                })
                .collect();
            if changed {
                let mut text = updated.join("\n");
                if existing.ends_with('\n') {
                    text.push('\n');
                }
                fs::write(live, text).map_err(|e| format!("无法写入 profile patch：{e}"))?;
            }
        }
        return Ok(());
    }
    let merged = if existing.trim().is_empty() {
        preset_text.to_string()
    } else {
        format!("{}\n{}", existing.trim_end(), preset_text)
    };
    fs::write(live, merged).map_err(|e| format!("无法写入 profile patch：{e}"))
}

/// 合并出厂版本豁免表（compatibility.json）：并集，保留用户已有条目。
fn merge_compatibility(live: &Path, preset_text: &str) -> Result<(), String> {
    let mut merged: serde_json::Map<String, serde_json::Value> = fs::read_to_string(live)
        .ok()
        .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
        .and_then(|value| value.as_object().cloned())
        .unwrap_or_default();
    let preset: serde_json::Value = serde_json::from_str(preset_text)
        .map_err(|e| format!("出厂豁免表非法：{e}"))?;
    if let Some(entries) = preset.as_object() {
        for (key, value) in entries {
            match merged.get_mut(key) {
                None => {
                    merged.insert(key.clone(), value.clone());
                }
                Some(existing) => {
                    // 豁免表做数组并集：用户已有条目保留，出厂新增的 dsh 版本并入（0.2 升级需要）
                    if let (Some(existing_values), Some(preset_values)) =
                        (existing.as_array().cloned(), value.as_array())
                    {
                        let mut out = existing_values;
                        for item in preset_values {
                            if !out.contains(item) {
                                out.push(item.clone());
                            }
                        }
                        *existing = serde_json::Value::Array(out);
                    }
                }
            }
        }
    }
    let text = serde_json::to_string_pretty(&serde_json::Value::Object(merged))
        .map_err(|e| format!("序列化豁免表失败：{e}"))?;
    fs::write(live, text).map_err(|e| format!("无法写入豁免表：{e}"))
}

/// 用随包 runtime 刷新 profile：备份旧 profile → 解压到暂存 → 原子换入 → 合并 patch。
/// 任一步失败都会把旧 profile 还原回去，绝不留下半损状态。
fn refresh_runtime(root: &Path, archive: &Path, expected: &str) -> Result<(), String> {
    let dsh_home = root.join(".dsh-home");
    fs::create_dir_all(&dsh_home).map_err(|e| format!("无法创建 DSH_HOME：{e}"))?;
    let profile = dsh_home.join("profiles/web");
    let stage = dsh_home.join(".runtime-stage");
    let _ = fs::remove_dir_all(&stage);
    fs::create_dir_all(&stage).map_err(|e| format!("无法创建暂存目录：{e}"))?;

    let mut command = Command::new("tar.exe");
    command.args(["-xf"]).arg(archive).arg("-C").arg(&stage);
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    let status = command
        .status()
        .map_err(|e| format!("无法解压离线 runtime：{e}"))?;
    if !status.success() {
        let _ = fs::remove_dir_all(&stage);
        return Err(format!("离线 runtime 解压失败：exit={status}"));
    }
    let staged_profile = stage.join("profiles/web");
    let staged_offline = stage.join("offline");
    let lock = runtime_lock(root)?;
    let staged_entry = staged_profile.join("node_modules/@deepseek-ai/dsh/lib/bin.js");
    let engine_name = Path::new(&lock.engine.tarball)
        .file_name()
        .and_then(|value| value.to_str())
        .ok_or_else(|| "运行时锁的 DSH tarball 文件名非法".to_string())?;
    if !staged_profile.join("package.json").is_file()
        || !staged_entry.is_file()
        || package_version(&staged_entry).as_deref() != Some(lock.engine.version.as_str())
        || !staged_offline.join("engines").join(engine_name).is_file()
    {
        let _ = fs::remove_dir_all(&stage);
        return Err(
            "离线 runtime 内容不完整（缺 profiles/web/package.json、DSH 引擎或 offline 资源）"
                .to_string(),
        );
    }

    let backup = root.join(format!(".dsh-home.pre-r9-{}", utc_stamp()));
    let offline = dsh_home.join("offline");
    let offline_backup = root.join(format!(".dsh-home.offline.pre-r9-{}", utc_stamp()));
    let preset_text = fs::read_to_string(staged_profile.join("cordis.patch.yml")).unwrap_or_default();
    let compat_text =
        fs::read_to_string(staged_profile.join("compatibility.json")).unwrap_or_default();
    let had_profile = fs::symlink_metadata(&profile).is_ok();
    let had_offline = fs::symlink_metadata(&offline).is_ok();
    if had_profile {
        fs::rename(&profile, &backup).map_err(|e| format!("无法备份旧 profile：{e}"))?;
    }
    if had_offline {
        fs::rename(&offline, &offline_backup)
            .map_err(|e| format!("无法备份旧 offline 资源：{e}"))?;
    }
    let install = (|| -> Result<(), String> {
        if let Some(parent) = profile.parent() {
            fs::create_dir_all(parent).map_err(|e| format!("无法创建 profiles 目录：{e}"))?;
        }
        fs::rename(&staged_profile, &profile).map_err(|e| format!("无法换入新 profile：{e}"))?;
        fs::rename(&staged_offline, &offline)
            .map_err(|e| format!("无法换入 offline 资源：{e}"))?;
        let live_patch = profile.join("cordis.patch.yml");
        if had_profile {
            let old_patch = backup.join("cordis.patch.yml");
            if old_patch.is_file() {
                fs::copy(&old_patch, &live_patch)
                    .map_err(|e| format!("无法沿用用户 patch：{e}"))?;
            }
        }
        merge_preset_patch(&live_patch, &preset_text)?;
        if !compat_text.trim().is_empty() {
            merge_compatibility(&profile.join("compatibility.json"), &compat_text)?;
        }
        let marker = serde_json::json!({ "build_id": expected, "refreshed_at": utc_stamp() });
        fs::write(profile.join("runtime-build.json"), marker.to_string())
            .map_err(|e| format!("无法写入 runtime 标记：{e}"))?;
        Ok(())
    })();
    if let Err(error) = install {
        let _ = fs::remove_dir_all(&profile);
        let _ = fs::remove_dir_all(&offline);
        if had_profile {
            let _ = fs::rename(&backup, &profile);
        }
        if had_offline {
            let _ = fs::rename(&offline_backup, &offline);
        }
        let _ = fs::remove_dir_all(&stage);
        return Err(format!("runtime 刷新失败（已回滚到旧 profile）：{error}"));
    }
    let _ = fs::remove_dir_all(&stage);
    Ok(())
}

/// 三态判定：①无 build-id → 阻断（安装包不完整）；②已就绪 → 跳过；③缺失/不一致 → 强制刷新。
fn ensure_runtime(root: &Path) -> Result<(), String> {
    let build_file = root.join("offline-3.0/runtime-web.build-id");
    let expected = fs::read_to_string(&build_file)
        .ok()
        .map(|value| value.trim().to_string())
        .filter(|value| !value.is_empty())
        .ok_or_else(|| {
            format!(
                "缺少 runtime 构建标识（安装包不完整，请用最新安装包覆盖安装）：{}",
                build_file.display()
            )
        })?;
    let profile = root.join(".dsh-home/profiles/web");
    let engine = profile.join("node_modules/@deepseek-ai/dsh/lib/bin.js");
    let installed = read_build_id(&profile.join("runtime-build.json"));
    let missing_dependencies = profile_missing_dependencies(root, &profile);
    let pnpm_ready = fs::read_to_string(profile.join("node_modules/.modules.yaml"))
        .ok()
        .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
        .map(|value| {
            value
                .get("nodeLinker")
                .and_then(|item| item.as_str())
                == Some("hoisted")
        })
        .unwrap_or(false);
    if profile.join("package.json").is_file()
        && installed.as_deref() == Some(expected.as_str())
        && (!runtime_profile_ready(root) || !missing_dependencies.is_empty() || !pnpm_ready)
    {
        eprintln!("[universal-workbench] profile 依赖入口不完整，尝试保留插件并修复");
        match repair_profile_dependencies(root) {
            Ok(()) if runtime_profile_ready(root)
                && profile_missing_dependencies(root, &profile).is_empty() =>
            {
                return Ok(());
            }
            Ok(()) => eprintln!(
                "[universal-workbench] profile 依赖修复后仍有缺项，执行 runtime 回退"
            ),
            Err(error) => eprintln!("[universal-workbench] profile 依赖修复失败，执行 runtime 回退：{error}"),
        }
    }
    if engine.is_file()
        && runtime_profile_ready(root)
        && installed.as_deref() == Some(expected.as_str())
        && missing_dependencies.is_empty()
        && pnpm_ready
    {
        return repair_pnpm_state(root);
    }
    if !missing_dependencies.is_empty() {
        eprintln!(
            "[universal-workbench] runtime profile 缺少 {} 个已声明依赖，执行原子恢复",
            missing_dependencies.len()
        );
    }
    let archive = root.join("offline-3.0/runtime-web.zip");
    if !archive.is_file() {
        return Err(format!("缺少离线 runtime：{}", archive.display()));
    }
    refresh_runtime(root, &archive, &expected)?;
    repair_pnpm_state(root)
}

fn http_ready(port: u16, path: &str) -> bool {
    let Ok(mut stream) = TcpStream::connect_timeout(
        &format!("127.0.0.1:{port}").parse().expect("loopback address"),
        Duration::from_millis(700),
    ) else {
        return false;
    };
    let _ = stream.set_read_timeout(Some(Duration::from_millis(1000)));
    let request = format!(
        "GET {path} HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nConnection: close\r\n\r\n"
    );
    if stream.write_all(request.as_bytes()).is_err() {
        return false;
    }
    let mut response = String::new();
    let _ = stream.read_to_string(&mut response);
    response
        .lines()
        .next()
        // DSH 0.3.0 protects web APIs with a per-launch token. An unauthenticated
        // loopback probe receives 401 while the server is healthy; the WebView
        // itself signs in through the token URL printed in tauri-web.log.
        .map(|line| line.contains(" 200 ") || line.contains(" 401 "))
        .unwrap_or(false)
}

fn available_port() -> Result<u16, String> {
    // 3081/3082 为随包第三方插件（dsh-pocket 代理）默认端口，避开以免互相争抢（2026-10-11 实测）。
    for port in (3080u16..=3180).filter(|value| *value != 3081 && *value != 3082) {
        if TcpListener::bind(("127.0.0.1", port)).is_ok() {
            return Ok(port);
        }
    }
    Err("3080-3180（跳过 3081/3082）均不可用".to_string())
}

fn spawn_server(root: &Path, port: u16) -> Result<Child, String> {
    ensure_runtime(root)?;
    relink_workbench_plugin(root)?;
    repair_profile_patch(root)?;
    if let Err(error) = repair_profile_plugins(root) {
        // Compatibility shims improve plugin-market and creative-mode behavior,
        // but a patch failure must not turn an otherwise usable profile into a
        // startup outage. The script writes its exact status to the DSH logs.
        eprintln!("[universal-workbench] 插件兼容修复未完成，继续启动：{error}");
    }
    let (node, dsh) = node_and_dsh(root)?;
    let dsh_home = root.join(".dsh-home");
    let portable_node = runtime_node_dir(root)?;
    let mut path_entries = vec![portable_node];
    if let Some(existing) = std::env::var_os("PATH") {
        path_entries.extend(std::env::split_paths(&existing));
    }
    let child_path = std::env::join_paths(path_entries)
        .map_err(|error| format!("无法构造便携 Node PATH：{error}"))?;
    fs::create_dir_all(&dsh_home).map_err(|e| format!("无法创建 DSH_HOME：{e}"))?;
    let logs = dsh_home.join("logs");
    fs::create_dir_all(&logs).map_err(|e| format!("无法创建日志目录：{e}"))?;
    // append 模式：服务自动重启时保留历史日志（供 runtime-status / 诊断面板读取）。
    let stdout = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(logs.join("tauri-web.log"))
        .map_err(|e| format!("无法创建启动日志：{e}"))?;
    let stderr = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(logs.join("tauri-web.err.log"))
        .map_err(|e| format!("无法创建错误日志：{e}"))?;
    let mut command = Command::new(node);
    command
        .arg(dsh)
        .args(["--profile", "web", "--no-open", "--port"])
        .arg(port.to_string())
        .current_dir(root)
        // DSH's plugin manager invokes `pnpm`; it must resolve the bundled 10.32.1,
        // never a machine-global pnpm 11 with a different store layout.
        .env("PATH", child_path)
        .env("DSH_HOME", &dsh_home)
        .env("UNIVERSAL_WORKBENCH_ROOT", root)
        // 插件宿主进程级加固：未处理拒绝不再杀死整个服务进程（仅告警并记录）。
        .env("NODE_OPTIONS", "--unhandled-rejections=warn")
        .stdin(Stdio::null())
        .stdout(Stdio::from(stdout))
        .stderr(Stdio::from(stderr));
    #[cfg(windows)]
    command.creation_flags(CREATE_NO_WINDOW);
    command
        .spawn()
        .map_err(|e| format!("无法启动 DSH：{e}"))
}

fn shell_url_from_log(root: &Path, port: u16) -> Option<String> {
    let log = root.join(".dsh-home/logs/tauri-web.log");
    let text = fs::read_to_string(log).ok()?;
    for line in text.lines().rev() {
        let Some(index) = line.find("dsh web: ") else { continue };
        let candidate = line[index + "dsh web: ".len()..].split_whitespace().next()?;
        if candidate.starts_with(&format!("http://127.0.0.1:{port}/")) && candidate.contains("token=") {
            return Some(candidate.to_string());
        }
    }
    None
}

fn shell_url_line_count(root: &Path) -> usize {
    let log = root.join(".dsh-home/logs/tauri-web.log");
    fs::read_to_string(log)
        .map(|text| text.lines().filter(|line| line.contains("dsh web: ")).count())
        .unwrap_or(0)
}

/// 等待日志中出现"新的"主壳 URL：min_count 为重启前已有的行数，防止误取旧 URL（旧 token/端口）。
fn wait_shell_url(root: &Path, port: u16, timeout: Duration, min_count: usize) -> Option<String> {
    let deadline = Instant::now() + timeout;
    while Instant::now() < deadline {
        if shell_url_line_count(root) > min_count {
            if let Some(url) = shell_url_from_log(root, port) {
                return Some(url);
            }
        }
        std::thread::sleep(Duration::from_millis(350));
    }
    None
}

fn wait_ready(port: u16, timeout: Duration) -> bool {
    let deadline = Instant::now() + timeout;
    while Instant::now() < deadline {
        if http_ready(port, "/workbench/api/app-page") {
            return true;
        }
        std::thread::sleep(Duration::from_millis(400));
    }
    false
}

/// 新窗口标题按 URL 区分（开发规范 / 草稿预览 / 独立驾驶舱）。
fn url_title(url: &tauri::Url) -> &'static str {
    let path = url.path();
    if path.starts_with("/workbench/api/custom/development-guide") {
        return "PiDSH Nexus · 开发规范";
    }
    if path.starts_with("/workbench/api/app-page") {
        if url.query().map(|value| value.contains("draft=")).unwrap_or(false) {
            return "PiDSH Nexus · 草稿预览";
        }
        return "PiDSH Nexus · 独立驾驶舱";
    }
    "PiDSH Nexus"
}

fn encode_data_url(html: &str) -> String {
    let mut out = String::with_capacity(html.len() * 2);
    for byte in html.as_bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => out.push(*byte as char),
            _ => out.push_str(&format!("%{byte:02X}")),
        }
    }
    out
}

/// 连续重启失败时的兜底页面：明确错误原因 + 日志路径，避免白屏。
fn nav_main_error_page(app: &tauri::AppHandle, root: &Path, reason: &str) {
    let logs = dsh_logs_dir(root);
    let html = format!(
        "<!doctype html><html lang=\"zh-CN\"><head><meta charset=\"utf-8\"><title>PiDSH Nexus · 服务启动失败</title>\
<style>body{{font-family:system-ui,'Segoe UI','Microsoft YaHei',sans-serif;background:#f4f6f8;color:#172033;margin:0;display:grid;place-items:center;min-height:100vh}}\
.card{{max-width:680px;background:#fff;border:1px solid #e4e7ec;border-radius:8px;padding:28px 32px;box-shadow:0 1px 3px rgba(16,24,40,.08)}}\
h1{{font-size:18px;margin:0 0 10px}}p{{font-size:13px;line-height:1.8;color:#475467;margin:6px 0}}code{{background:#f2f4f7;padding:1px 6px;border-radius:4px;font-size:12px}}</style></head><body>\
<div class=\"card\"><h1>本地服务启动失败</h1><p>后台服务连续多次启动失败，已停止自动重启。</p>\
<p>原因：<code>{reason}</code></p><p>请查看日志目录：<code>{logs}</code></p>\
<p>日志文件：tauri-web.log / tauri-web.err.log / server-exit.log。排除问题后重新启动应用。</p></div></body></html>",
        reason = reason.replace('<', "&lt;"),
        logs = logs.display(),
    );
    if let Some(window) = app.get_webview_window("main") {
        if let Ok(url) = format!("data:text/html;charset=utf-8,{}", encode_data_url(&html)).parse::<tauri::Url>() {
            let _ = window.navigate(url);
        }
    }
}

/// 服务重启成功后：主窗口切换到新壳 URL；独立窗口按原 path/query 迁移到新端口（其路由不依赖 token）。
fn reload_windows(app: &tauri::AppHandle, shell_url: &str) {
    let Ok(main_url) = shell_url.parse::<tauri::Url>() else {
        return;
    };
    for (label, window) in app.webview_windows() {
        if label == "main" {
            let _ = window.navigate(main_url.clone());
            continue;
        }
        if let Ok(current) = window.url() {
            let mut target = main_url.clone();
            target.set_path(current.path());
            target.set_query(current.query());
            let _ = window.navigate(target);
        }
    }
}

/// 服务监护线程：2s 周期检测子进程退出与 HTTP 存活；记录原因；按 3s/10s/30s
/// 退避自动重启（10 分钟内最多 3 次尝试，优先复用原端口）；成功则迁移窗口，
/// 预算耗尽则兜底错误页。
fn start_watchdog(app: tauri::AppHandle) {
    std::thread::spawn(move || loop {
        std::thread::sleep(Duration::from_secs(2));
        let state = app.state::<ServerState>();
        if state.exiting.load(Ordering::SeqCst) || state.supervision_stopped.load(Ordering::SeqCst) {
            return;
        }
        let exited_code = {
            let mut guard = state.child.lock().expect("server mutex poisoned");
            match guard.as_mut() {
                Some(child) => match child.try_wait() {
                    Ok(Some(status)) => Some(status.code().unwrap_or(-1)),
                    _ => None,
                },
                // 无子进程（上次重启失败已被清理）→ 视为需要继续尝试。
                None => Some(-1),
            }
        };
        let Ok(root) = app_root() else { continue };
        let port = *state.port.lock().expect("server mutex poisoned");
        let plugin_operation = plugin_operation_active(&root);
        if plugin_operation {
            state.unhealthy_checks.store(0, Ordering::SeqCst);
        }
        if exited_code.is_none() && !runtime_profile_ready(&root) && !plugin_operation {
            eprintln!("[universal-workbench] 检测到 profile 引擎文件丢失，停止服务并准备修复");
            let mut guard = state.child.lock().expect("server mutex poisoned");
            if let Some(child) = guard.as_mut() {
                kill_tree(child);
            }
            drop(guard);
            continue;
        }
        let restart_reason = "process_exit";
        if exited_code.is_none() && !plugin_operation {
            if http_ready(port, "/workbench/api/runtime-status") {
                state.unhealthy_checks.store(0, Ordering::SeqCst);
            } else {
                // A live child may be busy during a large plugin operation or a
                // heavy WebView test. Never kill it merely because an HTTP probe
                // timed out: 401/200 is liveness evidence, and a missing probe is
                // only a degraded health signal while the child PID is alive.
                let misses = state
                    .unhealthy_checks
                    .fetch_add(1, Ordering::SeqCst)
                    .saturating_add(1);
                if misses == UNHEALTHY_CHECK_LIMIT {
                    append_line(
                        &dsh_logs_dir(&root).join("server-health.log"),
                        &format!(
                            "{{\"at\":\"{}\",\"port\":{},\"pid\":{},\"misses\":{},\"action\":\"observe-only\"}}",
                            iso_utc(),
                            port,
                            state.child.lock().expect("server mutex poisoned").as_ref().map(|child| child.id()).unwrap_or(0),
                            misses
                        ),
                    );
                    eprintln!(
                        "[universal-workbench] 服务进程仍存活但 HTTP 连续 {misses} 次超时；仅记录降级，不重启进程"
                    );
                }
            }
        }        let Some(code) = exited_code else { continue };
        let exit_at = iso_utc();
        append_line(
            &dsh_logs_dir(&root).join("server-exit.log"),
            &format!(
                "{{\"at\":\"{exit_at}\",\"port\":{port},\"exit_code\":{code},\"reason\":\"{restart_reason}\"}}"
            ),
        );
        *state.last_exit.lock().expect("server mutex poisoned") = Some(serde_json::json!({
            "at": exit_at,
            "at_unix": unix_secs(),
            "code": code,
            "port": port,
            "reason": restart_reason,
        }));
        let _ = state.child.lock().expect("server mutex poisoned").take();
        write_marker(&root, &state, false);
        // 10 分钟窗口内的重启预算（含失败尝试）
        let now = unix_secs();
        {
            let mut attempts = state.attempts.lock().expect("server mutex poisoned");
            attempts.retain(|item| {
                now.saturating_sub(item.get("at_unix").and_then(|value| value.as_u64()).unwrap_or(0)) < 600
            });
        }
        let attempt_index = state.attempts.lock().expect("server mutex poisoned").len() + 1;
        if attempt_index > 3 {
            state.supervision_stopped.store(true, Ordering::SeqCst);
            write_marker(&root, &state, true);
            nav_main_error_page(&app, &root, "10 分钟内连续 3 次自动重启均失败");
            eprintln!("[universal-workbench] 服务连续重启失败，已停止自动重启（端口 {port}，退出码 {code}）");
            continue;
        }
        let delay = match attempt_index {
            1 => 3,
            2 => 10,
            _ => 30,
        };
        std::thread::sleep(Duration::from_secs(delay));
        if state.exiting.load(Ordering::SeqCst) {
            return;
        }
        let next_port = if TcpListener::bind(("127.0.0.1", port)).is_ok() {
            port
        } else {
            match available_port() {
                Ok(value) => value,
                Err(error) => {
                    state.attempts.lock().expect("server mutex poisoned").push(serde_json::json!({
                        "at": iso_utc(),
                        "at_unix": unix_secs(),
                        "exit_code": code,
                        "reason": restart_reason,
                        "attempt": attempt_index,
                        "port": port,
                        "ok": false,
                        "error": error,
                    }));
                    write_marker(&root, &state, false);
                    continue;
                }
            }
        };
        let baseline = shell_url_line_count(&root);
        let started_at = iso_utc();
        let restart_result = (|| -> Result<(Child, String), String> {
            let child = spawn_server(&root, next_port)?;
            let Some(url) = wait_shell_url(&root, next_port, Duration::from_secs(120), baseline) else {
                let mut child = child;
                kill_tree(&mut child);
                return Err(format!("主壳 120 秒内未就绪（端口 {next_port}）"));
            };
            if !wait_ready(next_port, Duration::from_secs(30)) {
                let mut child = child;
                kill_tree(&mut child);
                return Err(format!("工作台接口未就绪（端口 {next_port}）"));
            }
            Ok((child, url))
        })();
        match restart_result {
            Ok((child, url)) => {
                *state.child.lock().expect("server mutex poisoned") = Some(child);
                *state.port.lock().expect("server mutex poisoned") = next_port;
                state.attempts.lock().expect("server mutex poisoned").push(serde_json::json!({
                    "at": started_at,
                    "at_unix": unix_secs(),
                    "exit_code": code,
                    "reason": restart_reason,
                    "attempt": attempt_index,
                    "port": next_port,
                    "ok": true,
                }));
                *state.last_exit.lock().expect("server mutex poisoned") = None;
                state.unhealthy_checks.store(0, Ordering::SeqCst);
                write_marker(&root, &state, false);
                reload_windows(&app, &url);
                eprintln!("[universal-workbench] 服务已自动重启（第 {attempt_index} 次，端口 {next_port}）");
            }
            Err(error) => {
                state.attempts.lock().expect("server mutex poisoned").push(serde_json::json!({
                    "at": started_at,
                    "at_unix": unix_secs(),
                    "exit_code": code,
                    "reason": restart_reason,
                    "attempt": attempt_index,
                    "port": next_port,
                    "ok": false,
                    "error": error,
                }));
                write_marker(&root, &state, false);
                eprintln!("[universal-workbench] 服务自动重启失败：{error}");
            }
        }
    });
}

fn start_workbench(app: &tauri::App) -> Result<(), String> {
    let root = app_root()?;
    let port = available_port()?;
    // 先记录现有 URL 行数，再启动服务；否则 wait_shell_url 会立刻命中
    // tauri-web.log 中上一次运行留下的旧 token，窗口最终停在认证失败页。
    let shell_url_baseline = shell_url_line_count(&root);
    let mut owned_child = Some(spawn_server(&root, port)?);
    let shell_url = match wait_shell_url(&root, port, Duration::from_secs(120), shell_url_baseline) {
        Some(url) => url,
        None => {
            if let Some(mut child) = owned_child.take() {
                kill_tree(&mut child);
            }
            return Err(format!("DSH 主壳在 120 秒内未就绪，端口 {port}"));
        }
    };
    if !wait_ready(port, Duration::from_secs(30)) {
        if let Some(mut child) = owned_child.take() {
            kill_tree(&mut child);
        }
        return Err(format!("DSH 工作台接口未就绪，端口 {port}"));
    }
    if let Some(state) = app.try_state::<ServerState>() {
        *state.child.lock().expect("server mutex poisoned") = owned_child.take();
        *state.port.lock().expect("server mutex poisoned") = port;
        *state.started_at.lock().expect("server mutex poisoned") = iso_utc();
        *state.attempts.lock().expect("server mutex poisoned") = Vec::new();
        *state.last_exit.lock().expect("server mutex poisoned") = None;
        state.unhealthy_checks.store(0, Ordering::SeqCst);
        write_marker(&root, &state, false);
    }
    let url = shell_url
        .parse()
        .map_err(|e| format!("工作台 URL 非法：{e}"))?;
    // dev9：WebView2 默认丢弃 window.open（wry 无处理器时 SetHandled(true)）→ 独立驾驶舱点不动。
    // 接管新窗口请求：在应用内新开一个窗口承载请求的 URL（独立驾驶舱 / 开发规范 / 草稿预览等）。
    let standalone_counter = std::sync::Arc::new(std::sync::atomic::AtomicUsize::new(1));
    let app_handle = app.handle().clone();
    WebviewWindowBuilder::new(app, "main", WebviewUrl::External(url))
        .title("PiDSH Nexus · 全能工作台")
        .inner_size(1440.0, 900.0)
        .min_inner_size(1100.0, 700.0)
        .resizable(true)
        .center()
        .visible(true)
        .focused(true)
        .on_new_window(move |url, features| {
            let label = format!(
                "standalone-{}",
                standalone_counter.fetch_add(1, std::sync::atomic::Ordering::SeqCst)
            );
            let builder = WebviewWindowBuilder::new(&app_handle, &label, WebviewUrl::External(url.clone()))
                .title(url_title(&url))
                .inner_size(1280.0, 840.0)
                .min_inner_size(1000.0, 640.0)
                .resizable(true)
                .window_features(features);
            match builder.build() {
                Ok(window) => {
                    eprintln!("[universal-workbench] 独立驾驶舱窗口已创建：{url}");
                    tauri::webview::NewWindowResponse::Create { window }
                }
                Err(error) => {
                    eprintln!("[universal-workbench] 独立驾驶舱窗口创建失败：{error}");
                    tauri::webview::NewWindowResponse::Deny
                }
            }
        })
        .build()
        .map_err(|e| format!("无法创建原生窗口：{e}"))?;
    start_watchdog(app.handle().clone());
    Ok(())
}

fn main() {
    tauri::Builder::default()
        .manage(ServerState {
            child: Mutex::new(None),
            port: Mutex::new(0),
            exiting: AtomicBool::new(false),
            supervision_stopped: AtomicBool::new(false),
            attempts: Mutex::new(Vec::new()),
            last_exit: Mutex::new(None),
            started_at: Mutex::new(String::new()),
            unhealthy_checks: AtomicU8::new(0),
        })
        .plugin(tauri_plugin_single_instance::init(|app, _argv, _cwd| {
            if let Some(window) = app.get_webview_window("main") {
                let _ = window.show();
                let _ = window.set_focus();
            }
        }))
        .setup(|app| {
            if let Err(error) = start_workbench(app) {
                eprintln!("[universal-workbench] {error}");
                return Err(error.into());
            }
            Ok(())
        })
        .on_window_event(|window, event| {
            // 仅主窗口关闭时结束服务；独立驾驶舱 / 开发规范 / 预览窗口的关闭不影响后端（2026-10-11 修复）。
            if matches!(event, WindowEvent::CloseRequested { .. }) && window.label() == "main" {
                if let Some(state) = window.app_handle().try_state::<ServerState>() {
                    state.exiting.store(true, Ordering::SeqCst);
                    if let Some(mut child) = state.child.lock().expect("server mutex poisoned").take() {
                        kill_tree(&mut child);
                    }
                }
                // 主窗口关闭 = 退出应用：独立窗口（驾驶舱/开发规范/预览）一并关闭。
                window.app_handle().exit(0);
            }
        })
        .build(tauri::generate_context!())
        .expect("Universal Workbench 启动失败")
        .run(|app_handle, event| {
            if matches!(event, RunEvent::Exit) {
                if let Some(state) = app_handle.try_state::<ServerState>() {
                    state.exiting.store(true, Ordering::SeqCst);
                    if let Some(mut child) = state.child.lock().expect("server mutex poisoned").take() {
                        kill_tree(&mut child);
                    }
                }
            }
        });
}
