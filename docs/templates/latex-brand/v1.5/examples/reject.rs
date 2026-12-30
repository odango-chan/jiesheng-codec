// 只判断明文消息头
#[inline]
fn is_reject(pdu: &[u8]) -> bool {
    pdu.starts_with(&[0x7E, 0, 0x58])
}

fn main() {
    let msg = [0x7E, 0, 0x58];
    assert!(is_reject(&msg), "header");
}
