fn read_ksi(b: u8) -> (bool, u8) {
    (b & 0x08 != 0, b & 0x07)
}

#[test]
fn all_octets() {
    for b in 0..=255u8 {
        let r = b % 16;
        assert_eq!(read_ksi(b), (r / 8 == 1, r % 8));
    }
}
