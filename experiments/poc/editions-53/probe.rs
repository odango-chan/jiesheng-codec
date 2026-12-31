//! Bounded fixture inspector only. Does not implement Load or accept arbitrary schemas.
use prost_reflect::DescriptorPool;
use std::{env, fs};
type Check<T> = Result<T, &'static str>;

fn take<'a>(s: &mut &'a [u8], n: usize) -> Check<&'a [u8]> {
    let (v, rest) = s.split_at_checked(n).ok_or("truncated")?;
    *s = rest;
    Ok(v)
}

fn var(s: &mut &[u8]) -> Check<u64> {
    let mut n = 0;
    for shift in (0..=63).step_by(7) {
        let x = take(s, 1)?[0];
        if shift == 63 && x > 1 { return Err("overflow"); }
        n |= u64::from(x & 127) << shift;
        if x < 128 { return Ok(n); }
    }
    Err("varint")
}

#[derive(Clone, Copy)]
struct Field<'a> { tag: u64, kind: u64, data: &'a [u8], raw: &'a [u8] }

fn scan(mut s: &[u8]) -> Check<Vec<Field<'_>>> {
    let mut fields = Vec::new();
    while !s.is_empty() {
        if fields.len() >= 4096 { return Err("budget"); }
        let start = s;
        let key = var(&mut s)?;
        let (tag, kind) = (key >> 3, key & 7);
        if !(1..1<<29).contains(&tag) { return Err("tag"); }
        let data = match kind {
            0 => {
                let old = s;
                var(&mut s)?;
                &old[..old.len()-s.len()]
            }
            1 => take(&mut s, 8)?,
            2 => {
                let n = usize::try_from(var(&mut s)?).map_err(|_| "length")?;
                take(&mut s, n)?
            }
            5 => take(&mut s, 4)?,
            _ => return Err("wire type"),
        };
        fields.push(Field { tag, kind, data, raw: &start[..start.len()-s.len()] });
    }
    Ok(fields)
}

fn get(s: &[u8], tag: u64, kind: u64) -> Check<Option<&[u8]>> {
    let mut result = None;
    for f in scan(s)?.into_iter().filter(|f| f.tag == tag) {
        if f.kind != kind || result.is_some() { return Err("type or duplicate"); }
        result = Some(f.data);
    }
    Ok(result)
}

fn num(s: &[u8], tag: u64) -> Check<Option<u64>> {
    get(s, tag, 0)?.map(|mut x| var(&mut x)).transpose()
}

fn feature(opts: &[u8], tag: u64, inherited: u64) -> Check<u64> {
    let f = get(opts, tag, 2)?.unwrap_or_default();
    if scan(f)?.iter().any(|x| x.tag != 1) { return Err("unrecognized feature"); }
    match num(f, 1)?.unwrap_or(inherited) {
        n @ (1 | 2) => Ok(n),
        _ => Err("unsupported presence"),
    }
}

fn check_extension(s: &[u8]) -> Check<()> {
    let f = scan(s)?;
    if f.len() != 1 || f[0].tag != 1 || f[0].kind != 0 { return Err("extension shape"); }
    if num(s, 1)? != Some(0) { return Err("missing explicit zero"); }
    Ok(())
}

fn inspect(s: &[u8], mode: &str, audit: bool) -> Check<()> {
    if s.len() > 1024 * 1024 { return Err("budget"); }
    let mut files = std::collections::BTreeMap::new();
    for f in scan(s)? {
        if f.tag != 1 || f.kind != 2 { return Err("file"); }
        let name = get(f.data, 1, 2)?.ok_or("name")?;
        if files.insert(name, f.data).is_some() { return Err("duplicate file"); }
    }
    for name in ["google/protobuf/descriptor.proto", "options.proto", "values.proto", "root.proto"] {
        if !files.contains_key(name.as_bytes()) { return Err("closure"); }
    }
    let file = files[b"values.proto".as_slice()];
    if get(file, 9, 2)?.is_some() != audit { return Err("source info"); }
    if get(file, 12, 2)? != Some(b"editions") || num(file, 14)? != Some(1000) { return Err("edition"); }
    let default = feature(get(file, 8, 2)?.unwrap_or_default(), 50, 1)?;
    let msg = scan(file)?.into_iter().find(|f| f.tag == 4 && get(f.data, 1, 2) == Ok(Some(b"Value"))).ok_or("Value")?;
    let mut seen = Vec::new();
    for field in scan(msg.data)?.into_iter().filter(|f| f.tag == 2) {
        let opts = get(field.data, 8, 2)?.unwrap_or_default();
        let tag = num(field.data, 3)?.ok_or("number")?;
        if tag == 1 || tag == 2 {
            seen.push((tag, feature(opts, 21, default)?));
        }
        if tag == 1 {
            let ext = get(opts, 51001, 2)?.ok_or("missing option")?;
            check_extension(ext)?;
            let raw = scan(opts)?.into_iter().find(|f| f.tag == 51001).unwrap().raw;
            println!("{mode} audit={audit} original option {raw:02x?}");
        }
    }
    if seen != [(1, 1), (2, if mode == "B" { 2 } else { 1 })] { return Err("presence"); }
    Ok(())
}

fn main() {
    let args: Vec<_> = env::args().collect();
    if args[1] == "--help-probe" { return; }
    let data = fs::read(&args[2]).unwrap();
    let pool = DescriptorPool::decode(data.as_slice());
    if args[1] == "A" {
        pool.expect("proto3 control");
        println!("A pool accepted");
        return;
    }
    let error = pool.unwrap_err().to_string();
    assert!(error.contains("editions"), "{error}");
    println!("pool refused: {error}");
    for (i, path) in args[2..].iter().enumerate() {
        let data = fs::read(path).unwrap();
        inspect(&data, &args[1], i == 1).unwrap();
        assert!(inspect(&data, &args[1], i != 1).is_err());
        assert!(inspect(&data[..data.len()-1], &args[1], i == 1).is_err());
    }
    assert!(check_extension(&[8,0,8,0]).is_err());
    assert!(check_extension(&[8,0,16,1]).is_err());
    assert!(feature(&[10,2,8,3], 1, 1).is_err());
    assert!(scan(&[8,1].repeat(4097)).is_err());
    assert!(scan(&[0xff; 10]).is_err());
}
