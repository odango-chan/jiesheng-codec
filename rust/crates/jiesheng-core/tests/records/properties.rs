use jiesheng_core::OctetCount;
use jiesheng_core::wire::{
    BitOrder, BitPos, ByteOrder, Fault, Region, Scalar, WireError, WriteMap, bit_count,
    schema_offset, with_root,
};

fn region(start: u64, end: u64) -> Region {
    Region::new(BitPos(start), BitPos(end)).unwrap()
}

fn error(fault: Fault, bit: u64) -> WireError {
    WireError {
        fault,
        bit: Some(BitPos(bit)),
    }
}

#[test]
fn every_three_plus_five_read_and_both_independent_write_orders() {
    with_root(region(0, 8), |frame| {
        let zero = frame.cursor(BitPos(0)).unwrap();
        for octet in 0..=u8::MAX {
            let (a, next) = frame.read(&[octet], zero, Scalar::unsigned(3)).unwrap();
            assert_eq!((a, next.pos()), (u64::from(octet / 32), BitPos(3)));
            let (b, end) = frame.read(&[octet], next, Scalar::unsigned(5)).unwrap();
            assert_eq!(b, u64::from(octet % 32));
            frame.exact(end).unwrap();
        }
        for a in 0..8u8 {
            for b in 0..32u8 {
                let high = (0, 3, a);
                let low = (3, 5, b);
                for order in [[high, low], [low, high]] {
                    let mut image = [0xa5];
                    let mut mask = [0];
                    for (i, (offset, width, value)) in order.into_iter().enumerate() {
                        let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
                        frame
                            .write(
                                &mut map,
                                frame.relative(offset),
                                Scalar::unsigned(width),
                                u64::from(value),
                            )
                            .unwrap();
                        if i == 0 && offset == 0 {
                            assert_eq!((image, mask), ([32 * a + 5], [0xe0]));
                        } else if i == 0 {
                            assert_eq!((image, mask), ([0xa0 + b], [0x1f]));
                        }
                    }
                    assert_eq!((image, mask), ([32 * a + b], [0xff]));
                }
            }
        }
        assert_eq!(zero.pos(), BitPos(0));
    });
}

// Independent test oracle: transform a printed binary numeral by chunks,
// then splice it into a sentinel. Neither direction consumes the other's result.
fn printed(value: u64, width: usize, bytes: ByteOrder, bits: BitOrder) -> String {
    let numeral = format!("{value:0width$b}");
    let mut chunks: Vec<_> = numeral.as_bytes().chunks(8).collect();
    if bytes == ByteOrder::Little {
        chunks.reverse();
    }
    let mut result = String::new();
    for chunk in chunks {
        let text = std::str::from_utf8(chunk).unwrap();
        if bits == BitOrder::LsbFirst {
            result.extend(text.chars().rev());
        } else {
            result.push_str(text);
        }
    }
    result
}

fn pack(text: &str) -> Vec<u8> {
    let (octets, tail) = text.as_bytes().as_chunks::<8>();
    assert!(tail.is_empty());
    octets
        .iter()
        .map(|b| u8::from_str_radix(std::str::from_utf8(b).unwrap(), 2).unwrap())
        .collect()
}

#[test]
fn widths_alignments_and_orders_against_printed_numerals() {
    let mut count = 0;
    for width in 1..=64usize {
        for offset in 0..8 {
            for bytes in [ByteOrder::Big, ByteOrder::Little] {
                if bytes == ByteOrder::Little && !width.is_multiple_of(8) {
                    continue;
                }
                for bits in [BitOrder::MsbFirst, BitOrder::LsbFirst] {
                    let scalar = Scalar {
                        width: width as u64,
                        bytes,
                        bits,
                    };
                    let max = u64::MAX >> (64 - width);
                    for value in [0, max, 0x80_21_43_65_87_a9_cb_ed & max] {
                        let start = 8 + offset;
                        let end = start + width;
                        let mut expected = "10100101".repeat(11);
                        expected.replace_range(start..end, &printed(value, width, bytes, bits));
                        let mut owners = "0".repeat(88);
                        owners.replace_range(start..end, &"1".repeat(width));
                        let input = pack(&expected);
                        with_root(region(0, 88), |frame| {
                            let cursor = frame.cursor(BitPos(start as u64)).unwrap();
                            let (got, next) = frame.read(&input, cursor, scalar).unwrap();
                            assert_eq!((got, next.pos()), (value, BitPos(end as u64)));
                            let mut image = [0xa5; 11];
                            let mut mask = [0; 11];
                            let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
                            frame
                                .write(&mut map, frame.relative(start as u64), scalar, value)
                                .unwrap();
                            assert_eq!(image.as_slice(), input);
                            assert_eq!(mask.as_slice(), pack(&owners));
                        });
                        count += 1;
                    }
                }
            }
        }
    }
    assert_eq!(count, (64 + 8) * 8 * 2 * 3);
}

#[test]
fn last_bit_collision_does_not_commit_the_first_eight_octets() {
    with_root(region(0, 72), |frame| {
        let mut image = [0x55; 9];
        let mut marks = [0; 9];
        marks[8] = 2;
        let original = marks;
        let mut map = WriteMap::new(&mut image, &mut marks).unwrap();
        let failure = frame.write(&mut map, frame.relative(7), Scalar::unsigned(64), u64::MAX);
        assert_eq!(failure, Err(error(Fault::OverlappingOwnership, 70)));
        assert_eq!(image, [0x55; 9]);
        assert_eq!(marks, original);
    });
}

#[test]
fn gap_tail_and_group_are_local() {
    with_root(region(0, 8), |frame| {
        let mut image = [0];
        let mut marks = [0];
        let mut map = WriteMap::new(&mut image, &mut marks).unwrap();
        frame
            .write(&mut map, frame.relative(0), Scalar::unsigned(3), 5)
            .unwrap();
        assert_eq!(map.first_gap(frame.region()), Ok(Some(BitPos(3))));
        frame
            .write(&mut map, frame.relative(3), Scalar::unsigned(5), 3)
            .unwrap();
        assert_eq!(map.first_gap(frame.region()), Ok(None));
        assert_eq!(image, [0xa3]);
        let begin = frame.cursor(BitPos(0)).unwrap();
        let (a, middle) = frame.read(&[0xa3], begin, Scalar::unsigned(3)).unwrap();
        assert_eq!(a, 5);
        assert_eq!(frame.exact(middle), Err(error(Fault::TrailingInput, 3)));
        let (b, end) = frame.read(&[0xa3], middle, Scalar::unsigned(5)).unwrap();
        assert_eq!(b, 3);
        frame.exact(end).unwrap();

        let mut image = [0x5a];
        let mut marks = [0];
        let result = frame.bounded(region(0, 4), |inner| {
            let mut map = WriteMap::new(&mut image, &mut marks)?;
            inner.write(&mut map, inner.relative(0), Scalar::unsigned(8), 0xab)
        });
        assert_eq!(result, Err(error(Fault::OutOfRegion, 4)));
        assert_eq!((image, marks), ([0x5a], [0]));
        frame.exact(end).unwrap();
    });
}

#[test]
fn frame_origins_narrowing_and_stale_occurrences() {
    with_root(region(8, 64), |root| {
        let parent = root.relative(8);
        let parent_cursor = root.cursor(BitPos(16)).unwrap();
        assert_eq!(root.to_abs(parent, 0), Ok(BitPos(16)));
        let mut old = None;
        for (start, expected) in [(24, 32), (48, 56), (48, 56)] {
            root.child(region(start, start + 16), |child| {
                let at = child.relative(8);
                let cursor = child.cursor(BitPos(start))?;
                assert_eq!(
                    child.to_abs(parent, 1).unwrap_err().fault,
                    Fault::StaleFrame
                );
                let stale = child.read(&[0; 8], parent_cursor, Scalar::unsigned(1));
                assert_eq!(stale.unwrap_err().fault, Fault::StaleFrame);
                if let Some((prev, prev_cursor)) = old {
                    assert_eq!(child.to_abs(prev, 1).unwrap_err().fault, Fault::StaleFrame);
                    let result = child.read(&[0; 8], prev_cursor, Scalar::unsigned(1));
                    assert_eq!(result.unwrap_err().fault, Fault::StaleFrame);
                    let mut image = [0; 8];
                    let mut mask = [0; 8];
                    let mut map = WriteMap::new(&mut image, &mut mask)?;
                    let result = child.write(&mut map, prev, Scalar::unsigned(1), 1);
                    assert_eq!(result.unwrap_err().fault, Fault::StaleFrame);
                    assert_eq!((image, mask), ([0; 8], [0; 8]));
                }
                let (_, next) = child.read(&[0; 8], cursor, Scalar::unsigned(8))?;
                assert_eq!(next.pos(), BitPos(expected));
                assert_eq!(child.to_abs(at, 8)?, next.pos());
                assert_eq!(child.from_abs(next.pos())?, at);
                child.bounded(region(expected, expected + 8), |inner| {
                    assert_eq!(inner.to_abs(at, 8)?, BitPos(expected));
                    let mut image = [0; 8];
                    let mut mask = [0; 8];
                    let mut map = WriteMap::new(&mut image, &mut mask)?;
                    inner.write(&mut map, at, Scalar::unsigned(8), 0xd3)?;
                    let mut sent = [0; 8];
                    sent[(expected / 8) as usize] = 0xd3;
                    assert_eq!(image, sent);
                    Ok(())
                })?;
                old = Some((at, next));
                Ok(())
            })
            .unwrap();
            assert_eq!(root.to_abs(parent, 1), Ok(BitPos(16)));
            assert_eq!(root.region(), region(8, 64));
        }
        let failed = root.child(region(24, 40), |child| {
            child.bounded(region(32, 36), |narrow| {
                narrow.to_abs(narrow.relative(8), 5)
            })
        });
        assert_eq!(failed, Err(error(Fault::OutOfRegion, 36)));
        assert_eq!(root.to_abs(parent, 8), Ok(BitPos(16)));
        assert_eq!(root.region(), region(8, 64));
        assert_eq!(
            root.child(region(8, 65), |_| Ok(())),
            Err(error(Fault::OutOfRegion, 64))
        );
    });
}

#[test]
fn coordinates_overflow_and_end_boundaries() {
    assert_eq!(schema_offset(3, 5), Ok(19));
    for (octet, bit) in [(0, 1), (1, 0), (1, 9)] {
        let err = schema_offset(octet, bit).unwrap_err();
        assert_eq!(err.fault, Fault::InvalidDescriptorCoordinate);
        assert_eq!(err.bit, None);
    }
    let limit = u64::MAX / 8;
    assert_eq!(schema_offset(limit + 1, 1), Ok(u64::MAX));
    assert_eq!(
        schema_offset(limit + 2, 8).unwrap_err().fault,
        Fault::ArithmeticOverflow
    );
    assert_eq!(bit_count(OctetCount(limit)), Ok(u64::MAX - 7));
    assert_eq!(
        bit_count(OctetCount(limit + 1)).unwrap_err().fault,
        Fault::ArithmeticOverflow
    );
    assert_eq!(
        Region::new(BitPos(2), BitPos(1)),
        Err(error(Fault::InvalidRegion, 2))
    );
    with_root(region(8, u64::MAX), |frame| {
        let last = frame.relative(u64::MAX - 8);
        assert_eq!(frame.to_abs(last, 0), Ok(BitPos(u64::MAX)));
        assert_eq!(
            frame.to_abs(last, 1),
            Err(error(Fault::ArithmeticOverflow, u64::MAX))
        );
        assert_eq!(
            frame.to_abs(frame.relative(u64::MAX), 0),
            Err(error(Fault::ArithmeticOverflow, 8))
        );
        assert_eq!(frame.cursor(BitPos(7)), Err(error(Fault::InvalidCursor, 7)));
        let cursor = frame.cursor(BitPos(u64::MAX)).unwrap();
        let rejected = frame.read(&[], cursor, Scalar::unsigned(1));
        assert_eq!(rejected, Err(error(Fault::ArithmeticOverflow, u64::MAX)));
        assert_eq!(cursor.pos(), BitPos(u64::MAX));
    });
    with_root(region(0, 0), |frame| {
        let start = frame.cursor(BitPos(0)).unwrap();
        frame.exact(start).unwrap();
        assert_eq!(
            frame.to_abs(frame.relative(0), 1),
            Err(error(Fault::OutOfRegion, 0))
        );
        assert_eq!(
            frame.read(&[], start, Scalar::unsigned(1)),
            Err(error(Fault::TruncatedInput, 0))
        );
    });
}

#[test]
fn invalid_scalar_and_storage_rejections_preserve_state() {
    assert!(WriteMap::new(&mut [0], &mut []).is_err());
    with_root(region(0, 8), |frame| {
        let bad_order = Scalar {
            width: 7,
            bytes: ByteOrder::Little,
            bits: BitOrder::MsbFirst,
        };
        for (scalar, expected) in [
            (Scalar::unsigned(0), Fault::InvalidFieldWidth),
            (Scalar::unsigned(65), Fault::UnsupportedWidth),
            (Scalar::unsigned(u64::MAX), Fault::UnsupportedWidth),
            (bad_order, Fault::InvalidOrder),
        ] {
            let cursor = frame.cursor(BitPos(0)).unwrap();
            assert_eq!(frame.read(&[0], cursor, scalar), Err(error(expected, 0)));
            let mut image = [0xa5];
            let mut mask = [7];
            let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
            let result = frame.write(&mut map, frame.relative(0), scalar, 0);
            assert_eq!(result, Err(error(expected, 0)));
            assert_eq!((image, mask), ([0xa5], [7]));
        }
        for octet in 0..=u8::MAX {
            let mut image = [octet];
            let mut mask = [0x1f];
            let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
            let result = frame.write(&mut map, frame.relative(0), Scalar::unsigned(3), 8);
            assert_eq!(result, Err(error(Fault::ValueOutOfRange, 0)));
            assert_eq!((image, mask), ([octet], [0x1f]));
        }
    });
}

// Re-entering the same physical region must not revive a prior cursor.
#[test]
fn equal_bounds_do_not_reuse_access_rights() {
    with_root(region(0, 8), |frame| {
        let entry = frame.cursor(BitPos(0)).unwrap();
        let pos = frame.relative(4);
        let stale = frame
            .bounded(region(0, 8), |scope| scope.cursor(BitPos(0)))
            .unwrap();
        frame
            .bounded(region(0, 8), |scope| {
                assert_eq!(scope.to_abs(pos, 1)?, BitPos(4));
                for foreign in [entry, stale] {
                    let read = scope.read(&[0], foreign, Scalar::unsigned(1));
                    assert_eq!(read.unwrap_err().fault, Fault::StaleFrame);
                }
                Ok(())
            })
            .unwrap();
        assert!(frame.read(&[0], entry, Scalar::unsigned(1)).is_ok());
        assert!(frame.read(&[0], stale, Scalar::unsigned(1)).is_err());
    });
}

#[test]
fn one_bit_short_for_every_alignment_and_width() {
    for offset in 0..8 {
        for width in 1..=64 {
            let limit = offset + width - 1;
            with_root(region(0, limit), |frame| {
                let cursor = frame.cursor(BitPos(offset)).unwrap();
                let scalar = Scalar::unsigned(width);
                let reason = error(Fault::OutOfRegion, limit);
                assert_eq!(frame.read(&[0; 9], cursor, scalar), Err(reason));
                let mut image = [0xff; 9];
                let mut mask = [0; 9];
                let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
                let refused = frame.write(&mut map, frame.relative(offset), scalar, 0);
                assert_eq!(refused, Err(reason));
                assert_eq!((image, mask), ([0xff; 9], [0; 9]));
            });
        }
    }
}

#[test]
fn fitting_field_cannot_validate_an_oversized_region() {
    with_root(region(0, 9), |frame| {
        let start = frame.cursor(BitPos(0)).unwrap();
        let one = Scalar::unsigned(1);
        let read = frame.read(&[0x80], start, one);
        assert_eq!(read, Err(error(Fault::TruncatedInput, 8)));
        assert_eq!(start.pos(), BitPos(0));
        let mut image = [0x80];
        let mut marks = [0];
        let mut map = WriteMap::new(&mut image, &mut marks).unwrap();
        let write = frame.write(&mut map, frame.relative(0), one, 0);
        assert_eq!(write, Err(error(Fault::OutputTooSmall, 8)));
        assert_eq!((image, marks), ([0x80], [0]));
    });
}

#[test]
fn separate_nibbles_keep_the_first_transfer_on_second_refusal() {
    with_root(region(0, 4), |frame| {
        let start = frame.cursor(BitPos(0)).unwrap();
        let nibble = Scalar::unsigned(4);
        let reason = error(Fault::OutOfRegion, 4);
        let (value, next) = frame.read(&[0xab], start, nibble).unwrap();
        assert_eq!((value, next.pos()), (10, BitPos(4)));
        assert_eq!(frame.read(&[0xab], next, nibble), Err(reason));
        let mut image = [0x5a];
        let mut marks = [0];
        let mut map = WriteMap::new(&mut image, &mut marks).unwrap();
        frame
            .write(&mut map, frame.relative(0), nibble, 10)
            .unwrap();
        let second = frame.write(&mut map, frame.relative(4), nibble, 11);
        assert_eq!(second, Err(reason));
        assert_eq!((image, marks), ([0xaa], [0xf0]));
    });
}
