    if not 0 <= shape.count <= 15:
        raise ContractError("packet-filter count is 4 bits: expected 0..15")
    if shape.operation == 2:
        if shape.list_kind != "none" or shape.count != 0 or shape.trailer != "none":
            raise ContractError("delete: no list, count 0, no trailer")
    elif shape.operation == 6:
        if shape.list_kind != "none" or shape.count != 0:
            raise ContractError("modify-without-modifying: no list and count 0")
        if shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("modify-without-modifying: trailer is empty, P or PQ")
    elif shape.operation in {1, 3, 4}:
        if shape.list_kind != "full":
            raise ContractError("create/add/replace: selected list is full packet filters")
        if shape.operation in {1, 4} and not 0 <= shape.count <= 15:
            raise ContractError("create/replace: count is 0..15")
        if shape.operation == 3 and not 1 <= shape.count <= 15:
            raise ContractError("add: count is 1..15")
        if shape.operation == 1 and shape.trailer != "pq":
            raise ContractError("create: trailer must contain precedence and QFI")
        if shape.operation in {3, 4} and shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("add/replace: trailer is empty, P or PQ")
    elif shape.operation == 5:
        if shape.list_kind != "ids":
            raise ContractError("delete-filters: selected list is packet-filter identifiers")
        if not 1 <= shape.count <= 15:
            raise ContractError("delete-filters: count is 1..15")
        if shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("delete-filters: trailer is empty, P or PQ")

    if 1 <= shape.count <= 15 and shape.list_kind == "none":
        raise ContractError("a non-zero count cannot select an empty list")
    if shape.trailer in {"p", "pq"} and not 0 <= shape.precedence <= 255:
        raise ContractError("precedence is one octet: expected 0..255")
    if shape.trailer == "pq":
        if not 1 <= shape.qfi <= 63:
            raise ContractError("QFI is 6 bits and excludes zero: expected 1..63")

    trailer_octets = {"none": 0, "p": 1, "pq": 2}[shape.trailer]
    if shape.count != 0:
        raise ContractError("this teaching helper only builds zero-element lists")
    # This helper derives the shell for a zero-element list only. The length
    # counts the operation octet, list bytes and trailer octets after the
    # two-octet length field. Non-zero lists need the unmodelled element bytes.
    value_length = 1 + 0 + trailer_octets
    operation_octet = (shape.operation << 5) | shape.count  # DQR = 0
    return operation_octet, value_length
