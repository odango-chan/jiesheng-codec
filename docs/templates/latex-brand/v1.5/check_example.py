"""Check the finite model in Appendix A using Python 3. No external packages."""
from collections import Counter
from itertools import product

def read_octet(value):
    return (value & 0x08 != 0, value & 0x07)

def spec(value):
    flag, k = divmod(value % 16, 8)
    return bool(flag), k

def check():
    sample = {0xAB:(True,3),0x0B:(True,3),0xA3:(False,3),0xAC:(True,4)}
    for value, pair in sample.items():
        assert read_octet(value) == pair
    values = range(256)
    for b in values:
        assert read_octet(b) == spec(b)
    for a,b in product(values,repeat=2):
        assert (read_octet(a) == read_octet(b)) == (a % 16 == b % 16)
    counts = Counter(map(read_octet,values))
    assert len(counts) == 16 and set(counts.values()) == {16}
    print('OK: 4 examples, 256 inputs, 65,536 pairs, 16 classes of size 16.')

if __name__ == '__main__':
    check()
