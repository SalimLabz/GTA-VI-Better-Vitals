//! Start an external updater once from the script fiber, never DllMain.
//! It only installs after the runner has exited; no network on the game thread.
use std::{path::Path,process::Command,os::windows::process::CommandExt,sync::atomic::{AtomicBool,Ordering}};
static STARTED:AtomicBool=AtomicBool::new(false);
pub fn start(dir:&Path) {
 if STARTED.swap(true,Ordering::Relaxed){return}
 if std::fs::read_to_string(dir.join("settings.ini")).map(|s|s.lines().any(|l|l.trim().eq_ignore_ascii_case("auto_update=0"))).unwrap_or(false){return}
 let helper=dir.join("AutoUpdate.ps1");
 if !helper.is_file(){return}
 let Some(system)=std::env::var_os("SystemRoot") else{return};
 let exe=std::path::PathBuf::from(system).join("System32/WindowsPowerShell/v1.0/powershell.exe");
 let _=Command::new(exe).args(["-NoLogo","-NoProfile","-NonInteractive","-ExecutionPolicy","RemoteSigned","-File"]).arg(helper)
 .arg("-GamePid").arg(std::process::id().to_string()).arg("-Mods").arg(dir.parent().unwrap_or(dir))
 .creation_flags(0x08000000).spawn();
}
