"""Finite differential checks for the illustrative TLV language only."""
from itertools import product

def step(b, p, e):
    if e - p < 2:
        return None
    size = b[p + 1]
    if size > e - p - 2:
        return None
    q = p + 2 + size
    return (b[p], b[p + 2:q]), q

def decode(b, p, e):
    x, items = p, []
    while x < e:
        result = step(b, x, e)
        if result is None:
            return None, p
        item, x = result
        items.append(item)
    return items, x

def encode(items):
    return b''.join(bytes((t, len(v))) + v for t, v in items)

def partitions(word):
    if not word:
        yield []
    for cut in range(2, len(word) + 1):
        if word[1] == cut - 2:
            for suffix in partitions(word[cut:]):
                yield [(word[0], word[2:cut])] + suffix

if __name__ == "__main__":
    accepted = failed = 0
    for length in range(8):
        for w in product(range(3), repeat=length):
            word = bytes(w)
            expected = list(partitions(word))
            assert len(expected) <= 1
            for prefix, tail in [(b'', b''), (b'\x82', b'\xff'*3)]:
                start, end = len(prefix), len(prefix)+length
                got = decode(prefix + word + tail, start, end)
                assert got == ((expected[0], end) if expected else (None, start))
                if expected:
                    assert encode(got[0]) == word
            accepted += bool(expected)
            failed += not expected
    assert (accepted, failed) == (1102, 2178)
    print("words", accepted+failed, "accepted", accepted, "rejected", failed)
    print("case executions", (accepted+failed)*2)
    for b, e in [('0100',2), ('01017F0200',5), ('0102AABB',3), ('010002',3), ('0100',0)]:
        print(b,e,decode(bytes.fromhex(b),0,e))
