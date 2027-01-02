//! External admission probe only. Link the unmodified core pinned by CI.
use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::contract::SourceContract;
use jiesheng_core::descriptor::{read_descriptor, DescriptorLimits};
use jiesheng_core::error::{Code, Phase};
use jiesheng_core::plan::PlanStore;
use std::{env, fs, sync::Arc};

fn limits(n: usize) -> Limits {
    let mut out = Limits::ZERO;
    for dim in Dimension::ALL {
        out.set(dim, u64::try_from(n).unwrap() + 10_000_000);
    }
    out
}

fn main() {
    let mut store = PlanStore::default();
    let mut attempted = 0;
    let mut success = 0;
    let mut files: Vec<_> = env::args().skip(1).collect();
    let candidate = files.pop().unwrap();
    for path in files {
        let input = fs::read(&path).unwrap();
        attempted += 1;
        let key = path.rsplit('/').next().unwrap();
        match store.load(key, &input, limits(input.len()), DescriptorLimits::default()) {
            Ok(_) => {
                success += 1;
                println!("RC1\t{key}\tOK");
            }
            Err(e) => {
                assert_eq!(e.phase, Phase::Lower);
                assert_eq!(e.code, Code::UnsupportedRequiredConstruct);
                println!("RC1\t{key}\t{:?}\t{:?}\t{}", e.phase, e.code, e.path);
            }
        }
    }
    println!("Control attempts={attempted} loaded={success}");
    assert_eq!(attempted, 58);
    assert_eq!(success, 28);
    let previous = store.current().unwrap().clone();
    let bytes = fs::read(candidate).unwrap();
    let resource = limits(bytes.len());
    let name = "nas.pb";
    let d = read_descriptor(name, &bytes, resource, DescriptorLimits::default())
        .unwrap_or_else(|e| panic!("read failed with {:?}", e.code));
    println!("Candidate read OK");
    SourceContract::build(d).unwrap_or_else(|e| panic!("resolve failed with {:?}", e.code));
    println!("Candidate resolve OK");
    let err = match store.load(name, &bytes, limits(bytes.len()), DescriptorLimits::default()) {
        Ok(_) => panic!("unexpected admission of the unprofiled authoring closure"),
        Err(e) => e,
    };
    println!("Candidate load {:?} {:?} {}", err.phase, err.code, err.path);
    assert_eq!(err.phase, Phase::Lower);
    assert_eq!(err.code, Code::UnresolvableDeclaredDependency);
    assert_eq!(err.path.to_string(), "profile");
    assert!(Arc::ptr_eq(&previous, store.current().unwrap()));
    println!("Candidate failed replacement retained the previous plan");
}
