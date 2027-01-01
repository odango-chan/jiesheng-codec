//! Diagnostic NAS Load preflight over the generated 58-entry RC1 snapshot.
//!
//! This is admission evidence only. It does not claim batch 05 or batch 06
//! completion and does not exercise Decode or Encode.

use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::descriptor::DescriptorLimits;
use jiesheng_core::plan::PlanStore;
use std::env;
use std::error::Error;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

fn roomy_limits(bytes: usize) -> Limits {
    let n = u64::try_from(bytes).expect("descriptor length fits u64");
    let big = n + 10_000_000;
    let mut limits = Limits::ZERO;
    for dimension in Dimension::ALL {
        limits.set(dimension, big);
    }
    limits
}

fn protoc() -> PathBuf {
    PathBuf::from(env::var_os("PROTOC").expect("set PROTOC to protoc 37.1"))
}

fn protoc_include() -> PathBuf {
    PathBuf::from(env::var_os("PROTOC_INCLUDE").expect("set PROTOC_INCLUDE"))
}

fn main() -> Result<(), Box<dyn Error>> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()?;
    let nas = root.join("examples/NAS");
    let entries = nas.join("entry");
    let mut names = fs::read_dir(&entries)?
        .filter_map(|entry| entry.ok())
        .filter_map(|entry| {
            let name = entry.file_name().into_string().ok()?;
            name.strip_suffix(".proto").map(str::to_string)
        })
        .collect::<Vec<_>>();
    names.sort();
    if names.len() != 58 {
        return Err(format!("expected 58 NAS entry files, found {}", names.len()).into());
    }
    let include = protoc_include();
    let dir = env::temp_dir().join(format!("jiesheng-nas-preflight-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir)?;
    let mut ok = 0usize;
    let mut failed = 0usize;
    for name in &names {
        let output = dir.join(format!("{name}.pb"));
        let source = format!("entry/{name}.proto");
        let status = Command::new(protoc())
            .arg(format!("-I{}", nas.display()))
            .arg(format!("-I{}", include.display()))
            .arg("--include_imports")
            .arg(format!("--descriptor_set_out={}", output.display()))
            .arg(&source)
            .status()?;
        if !status.success() {
            return Err(format!("protoc failed for {source}").into());
        }
        let bytes = fs::read(&output)?;
        let mut store = PlanStore::default();
        match store.load(
            &format!("{name}.pb"),
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        ) {
            Ok(_) => {
                ok += 1;
                println!("{name}\tLOAD_OK");
            }
            Err(error) => {
                failed += 1;
                println!(
                    "{name}\tLOAD_FAIL\tphase={:?}\tcode={:?}\torigin={:?}\tpath={}\tartifact={}",
                    error.phase, error.code, error.origin, error.path, error.artifact
                );
            }
        }
    }
    let _ = fs::remove_dir_all(&dir);
    println!(
        "TOTAL\tentries={}\tload_ok={ok}\tload_fail={failed}",
        names.len()
    );
    Ok(())
}
