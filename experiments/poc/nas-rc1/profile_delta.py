"""NAS-only corrections to the pinned rule payloads. No production runtime."""
import re
import editions
from google.protobuf import text_format

SUCI = "R-5GMM-MOBILE-IDENTITY-SUCI-VARIANT"
SD = "R-5GMM-EXTENDED-REJECTED-NSSAI-SD-PRESENCE"
LENGTH = "R-5GMM-EXTENDED-REJECTED-NSSAI-ENTRY-LENGTH"
PRE = "R-QOSRULE-PRECEDENCE"
QFI = "R-QOSRULE-QFI-OCTET"
COUNT = "R-COUNT-QOSRULE-PACKET-FILTERS"
LAYOUT = "R-QOSRULE-LAYOUT"
SHAPE = "R-5GMM-SOR-GAD-SHAPE-DESCRIPTION"
GAD = "R-5GMM-SOR-GAD-LAYOUT"
ENTRY = "R-5GMM-SOR-GAD-ENTRY-LAYOUT"
TV3 = {"R-DELEGATED-" + key: n for key, n in {
    "AUTHENTICATION_PARAMETER_RAND": 16, "EPS_NAS_SECURITY_ALGORITHMS": 1,
    "TIME_ZONE": 1, "TIME_ZONE_AND_TIME": 7, "GPRS_TIMER": 1}.items()}
TV1 = {"R-DELEGATED-" + key for key in (
    "IMEISV_REQUEST", "NON3GPP_NW_PROVIDED_POLICIES", "RELEASE_ASSISTANCE_INDICATION")}
PAIR = "R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING"
DL_INFO = "R-DLNASTRANSPORT-ADDITIONAL-INFORMATION"
CP_INFO = "R-CPSERVICEREQ-ADDITIONAL-INFORMATION"
CP_ID = "R-CPSERVICEREQ-PDU-SESSION-ID"
SESSION_IDS = {CP_ID, "R-ULNASTRANSPORT-PDU-SESSION-ID", "R-DLNASTRANSPORT-PDU-SESSION-ID"}
# Remaining O bindings in the #28 ledger (93..122). The three C rules
# and two previously corrected O rules have their own amendments below.
SEND_ONLY = {
    "R-PDUSESSESTACC-PDU-ADDRESS",  # 93
    "R-PDUSESSESTREJ-BACK-OFF-TIMER-VALUE",  # 94
    "R-PDUSESSESTREJ-ALLOWED-SSC-MODE",  # 95
    "R-PDUSESSESTREJ-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR",  # 96
    "R-PDUSESSESTREJ-RE-ATTEMPT-INDICATOR",  # 97
    "R-PDUSESSMODREJ-BACK-OFF-TIMER-VALUE",  # 98
    "R-PDUSESSMODREJ-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR",  # 99
    "R-PDUSESSMODREJ-RE-ATTEMPT-INDICATOR",  # 100
    "R-PDUSESSRELCMD-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR",  # 101
    "R-REGREQ-PAYLOAD-CONTAINER-TYPE",  # 104
    "R-REGREQ-REQUESTED-T3512-VALUE",  # 105
    "R-REGREJ-LOWER-BOUND-TIMER-VALUE",  # 106
    "R-REGREJ-EXTENDED-FIVE-GMM-CAUSE",  # 107
    "R-ULNASTRANSPORT-MA-PDU-SESSION-INFORMATION",  # 110
    "R-ULNASTRANSPORT-NON-3GPP-ACCESS-PATH-SWITCHING-INDICATION",  # 111
    "R-ULNASTRANSPORT-PAYLOAD-CONTAINER-INFORMATION",  # 112
    "R-DLNASTRANSPORT-BACK-OFF-TIMER-VALUE",  # 115
    "R-DLNASTRANSPORT-LOWER-BOUND-TIMER-VALUE",  # 116
    "R-DEREGREQUETERM-LOWER-BOUND-TIMER-VALUE",  # 117
    "R-SERVICEREJ-LOWER-BOUND-TIMER-VALUE",  # 118
    "R-SECMODECMD-REPLAYED-S1-UE-SECURITY-CAPABILITIES",  # 119
    "R-CPSERVICEREQ-PAYLOAD-CONTAINER-TYPE",  # 120
}
DURATION = "R-DELEGATED-TIME_DURATION"
UNKNOWN6 = "R-DELEGATED-UNKNOWN-TYPE-6-IE"
VARIANT6 = "R-TYPE-6-IE-CONTAINER-VARIANT"
IPHC = "R-IPHC-ADDITIONAL-PARAMETERS"
ECS = "R-ECS-OPTIONAL-INFORMATION-PRESENCE"
IPHC_LAYOUT = "R-IPHC-CONFIGURATION-LAYOUT"
ECS_LAYOUT = "R-ECS-ADDRESS-LAYOUT"
TAIL_RULES = {IPHC, ECS, IPHC_LAYOUT, ECS_LAYOUT}

CHANGED = {*TAIL_RULES, UNKNOWN6, VARIANT6, *editions.PIN, *SEND_ONLY, *SESSION_IDS, DL_INFO, CP_INFO, PAIR, LAYOUT, SUCI, SD, LENGTH, PRE, QFI, COUNT, SHAPE, GAD, ENTRY, *TV1, *TV3}


def profile_types(src):
    # Private NAS payload types. The generic options and the v8 input are unchanged.
    enum = "enum NasConditionOperandKind {"
    count = "message NasCountCase {"
    assert src.count(enum) == src.count(count) == 1
    assert src.count("message NasDelegatedRule {") == 1
    src = src.replace("message NasDelegatedRule {",
                      "message NasDelegatedRule {\n"
                      "  repeated uint32 comprehension_required_iei = 11;\n"
                      "  bool unknown_receive_only = 12;")
    return src.replace(
        "NAS_CONDITION_OPERAND_KIND_SEQUENCE_SUCCESSOR = 6;",
        "NAS_CONDITION_OPERAND_KIND_SEQUENCE_SUCCESSOR = 6;\n"
        "  NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS = 7;").replace(
        count, count + "\n  optional uint32 min_count = 6;").replace(
        "NAS_DELEGATION_BOUNDARY_UNSPECIFIED = 0;",
        "NAS_DELEGATION_BOUNDARY_UNSPECIFIED = 0;\n"
        "  NAS_DELEGATION_BOUNDARY_TV_NIBBLE = 5;\n"
        "  NAS_DELEGATION_BOUNDARY_SHAPE_TABLE = 6;")


def require_type(b, lib):
    # The CP request also has a small-data branch. Never read that branch
    # as an outer selector, and never substitute zero for a missing type.
    expr = b.expression
    original = lib.NasConditionExpression()
    original.CopyFrom(expr)
    expr.Clear()
    guard = expr.all_of.operands.add().operand
    guard.kind = lib.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE
    guard.operator = lib.NAS_CONDITION_OPERATOR_PRESENT
    guard.field.message = b.field.message
    guard.field.field = "payload_container_type"
    expr.all_of.operands.add().CopyFrom(original)


def split_tail(rule, lib):
    # The input is already inside an independently delimited IE. Each leaf
    # observes the unconsumed octets at its own cursor. No parent lookahead.
    if rule.id in (IPHC_LAYOUT, ECS_LAYOUT):
        steps = rule.element_layout.steps
        block = steps[-2]
        assert block.condition_rule_id == (IPHC if rule.id == IPHC_LAYOUT else ECS)
        assert steps[-1].kind == lib.NAS_LAYOUT_STEP_KIND_END
        leaves = list(block.steps)
        assert len(leaves) == (2 if rule.id == IPHC_LAYOUT else 3)
        assert all(x.kind == lib.NAS_LAYOUT_STEP_KIND_FIELD for x in leaves)
        end = steps[-1]
        del steps[-2:]
        steps.extend([*leaves, end])
        rule.summary = ("Apply each conditional tail field at its own cursor after the fixed "
                        "or selected prefix. Require an independent IE end before access.")
        return
    bindings = rule.condition.bindings
    assert len(bindings) == (2 if rule.id == IPHC else 3)
    for b in list(bindings):
        assert b.scope == lib.NAS_CONDITION_SCOPE_BOTH
        assert b.presence_relation == lib.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
        if rule.id == ECS and b.field.field != "information_indicators":
            # Preserve both tests. Never read a child of an absent indicator.
            operands = b.expression.all_of.operands
            assert len(operands) == 2
            flag, address = list(operands)
            del operands[:]
            operands.add().CopyFrom(address)
            present = operands.add().operand
            present.kind = lib.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE
            present.operator = lib.NAS_CONDITION_OPERATOR_PRESENT
            present.field.field = "information_indicators"
            operands.add().CopyFrom(flag)
            continue
        b.scope = lib.NAS_CONDITION_SCOPE_ENCODE
        rx = bindings.add()
        rx.CopyFrom(b)
        rx.scope = lib.NAS_CONDITION_SCOPE_DECODE
        rx.expression.Clear()
        if rule.id == ECS:
            tests = rx.expression.all_of.operands
            addr = tests.add().operand
            addr.kind = lib.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
            addr.operator = lib.NAS_CONDITION_OPERATOR_IN
            addr.field.field = "type_of_ecs_address"
            addr.enum_values.extend(["ECS_ADDRESS_TYPE_"+t for t in ("IPV4","IPV6","FQDN")])
            rem = tests.add().operand
        else:
            rem = rx.expression.operand
        rem.kind = lib.NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS
        rem.operator = lib.NAS_CONDITION_OPERATOR_NOT_IN
        rem.integer_values.append(0)
    rule.summary = ("Receive the type after three fixed octets if any octets remain, then a "
                    "nonempty opaque remainder if present. Send only paired fields."
                    if rule.id == IPHC else
                    "Receive indicators in the bounded remainder of a known address after validity. "
                    "Read each indicated child separately. Send indicators only with children.")
    rule.condition.context_description = rule.summary


def amend(original, lib):
    rule = lib.NasRuleDefinition.FromString(original.SerializeToString())
    if rule.id in editions.PIN:
        delegate = rule.delegated
        assert delegate.value_domain_delegated and delegate.specification != editions.PIN[rule.id]
        delegate.specification = editions.PIN[rule.id]
    if rule.id == UNKNOWN6:
        d = rule.delegated
        assert d.boundary == lib.NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED
        d.specification = "Embedded owner unidentified in TS 24.501 V19.6.2 table 8.2.7.54.1.1"
        d.unknown_receive_only = True
        d.comprehension_required_iei.extend([0x7e, 0x7f])
        rule.summary = ("Use embedded TLV-E. Unknown 7E/7F require comprehension under TS 24.007 "
                        "V19.5.0 11.2.5 and TS 24.501 7.5. Ignore other bounded unknowns under 7.6.4.1.")
    elif rule.id == VARIANT6:
        rule.summary = ("Tags 01..04 select their respective defined types. Other codes select the "
                        "unknown arm for receive observation only. Its delegate distinguishes "
                        "comprehension-required codes. Selection grants no send permission.")
    elif rule.id == DURATION:
        d = rule.delegated
        assert d.boundary == lib.NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED and d.boundary_known
        d.boundary = lib.NAS_DELEGATION_BOUNDARY_FIXED_OCTETS
        d.fixed_octets = 3
        d.boundary_spec_ref = "TS 24.501 9.11.2.19 to TS 24.301 V19.8.0 9.9.3.68, octets 3..5"
        rule.summary = "Three value octets in seconds. No IEI or LI in the independent value."
    elif rule.id in SEND_ONLY:
        b, = rule.condition.bindings
        assert b.scope == lib.NAS_CONDITION_SCOPE_BOTH
        b.scope = lib.NAS_CONDITION_SCOPE_ENCODE
        if rule.id == "R-PDUSESSESTREJ-RE-ATTEMPT-INDICATOR":
            # §6.4.1.4.1 adds an independent permission without a timer.
            timerless = ["FIVE_GSM_CAUSE_PDU_SESSION_TYPE_"+name+"_ONLY_ALLOWED"
                         for name in ("IPV4", "IPV6", "IPV4V6", "UNSTRUCTURED", "ETHERNET")]
            prior = lib.NasConditionExpression()
            prior.CopyFrom(b.expression)
            timer, cause = prior.all_of.operands
            assert timer.operand.operator == lib.NAS_CONDITION_OPERATOR_PRESENT
            assert cause.operand.operator == lib.NAS_CONDITION_OPERATOR_NOT_IN
            b.expression.Clear()
            arms = b.expression.any_of.operands
            arms.add().CopyFrom(prior)
            arms[0].all_of.operands[1].operand.enum_values.extend(timerless)
            other = arms.add().all_of.operands
            other.add().CopyFrom(timer)
            other[0].operand.operator = lib.NAS_CONDITION_OPERATOR_ABSENT
            other.add().CopyFrom(cause)
            other[1].operand.operator = lib.NAS_CONDITION_OPERATOR_IN
            other[1].operand.enum_values[:] = timerless
            rule.summary = ("Send with an eligible timer or without a timer for 50/51/57/58/61 "
                            "under 6.4.1.4.1. Other process requirements still apply.")
            rule.condition.context_description = rule.summary
        elif rule.id == "R-PDUSESSMODREJ-BACK-OFF-TIMER-VALUE":
            # §6.4.2.4.1/.2: congestion has its own process gate.
            op = b.expression.operand
            assert op.operator == lib.NAS_CONDITION_OPERATOR_NOT_IN
            for suffix in ("", "_FOR_SPECIFIC_SLICE_AND_DNN", "_FOR_SPECIFIC_SLICE"):
                op.enum_values.remove("FIVE_GSM_CAUSE_INSUFFICIENT_RESOURCES"+suffix)
            rule.summary = ("Permit the separate 26/67/69 congestion branch structurally. "
                            "The procedure excludes priority and emergency cases under 6.4.2.4.1.")
            rule.condition.context_description = rule.summary
    elif rule.id in SESSION_IDS:
        # #28 rows 108, 113, 121. Same positive trigger in both directions.
        # An O field has no missing diagnosis. These three are C.
        b, = rule.condition.bindings
        assert b.scope == lib.NAS_CONDITION_SCOPE_BOTH and b.field.field == "pdu_session_id"
        assert b.presence_relation == lib.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
        cp = rule.id == CP_ID
        assert list(b.expression.operand.integer_values) == ([8] if cp else [1, 8])
        b.presence_relation = lib.NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY
        if cp:
            require_type(b, lib)
        rule.summary = (("Effective outer type 8" if cp else "Outer type 1 or 8")
                        + " requires the PDU session ID on send and receive. "
                          "A false trigger supplies no static prohibition.")
        rule.condition.context_description = rule.summary
    elif rule.id in (DL_INFO, CP_INFO):
        # #28 rows 114/122. O-field transmission constraints never become
        # receive presence errors. Routing endpoints stay outside the Codec.
        b, = rule.condition.bindings
        assert b.scope == lib.NAS_CONDITION_SCOPE_BOTH and b.field.field == "additional_information"
        b.scope = lib.NAS_CONDITION_SCOPE_ENCODE
        expr = b.expression
        if rule.id == DL_INFO:
            assert list(expr.operand.integer_values) == [3, 7, 11, 12]
            assert b.presence_relation == lib.NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY
            expr.operand.integer_values.remove(7)
            rule.summary = ("Send routing for 3, 11 and 12 under the message table. "
                            "For type 7 the procedure distinguishes AMF and LMF endpoints.")
        else:
            assert b.presence_relation == lib.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY
            assert list(expr.operand.integer_values) == [7]
            require_type(b, lib)
            rule.summary = ("Restricted send: additional information requires an effective type 7. "
                            "Never read a missing optional selector or import the small-data field.")
        rule.condition.context_description = rule.summary
    elif rule.id == PAIR:
        pair = rule.consistency.sequence_pairing
        assert list(pair.first_values) == [0x40] and list(pair.second_values) == [0x70]
        assert pair.one_to_one and pair.adjacent
        pair.one_to_one = False
        rule.summary = ("Each payload type requires an immediately following payload. "
                        "A payload does not require a preceding type.")
    elif rule.id in TV1 or rule.id in TV3:
        d = rule.delegated
        assert d.boundary == lib.NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED
        assert d.boundary_known and d.value_domain_delegated and not d.fixed_octets and not d.variant_octets
        if rule.id in TV1:
            d.boundary = lib.NAS_DELEGATION_BOUNDARY_TV_NIBBLE
            d.note = "Low nibble only. Hand off a single zero-extended octet. The high tag belongs to the caller."
        else:
            d.boundary = lib.NAS_DELEGATION_BOUNDARY_FIXED_OCTETS
            d.fixed_octets = TV3[rule.id]
            d.note = "Fixed value after the TV tag. No length field."
    elif rule.id == SHAPE:
        # The generated file already supplies a versioned, rule-keyed BOUNDARY.
        # Validate that join in every closure. Never promote the source registry.
        d = rule.delegated
        assert rule.readiness == lib.NAS_RULE_READINESS_INCOMPLETE and not d.boundary_known
        rule.readiness = lib.NAS_RULE_READINESS_DELEGATED
        rule.readiness_note = "Framing only for defined selector rows. Require the matching BOUNDARY at admission."
        rule.summary = "Use the raw preceding shape octet to delimit the delegated description."
        d.boundary = lib.NAS_DELEGATION_BOUNDARY_SHAPE_TABLE
        d.boundary_known = True
        d.specification = "3GPP TS 23.032 V19.0.0"
        d.boundary_spec_ref = "TS 24.501 V19.6.2 fig. 9.11.3.51.11C and TS 23.032 V19.0.0 table 2a, 7.3"
    elif rule.id in (GAD, ENTRY):
        rule.summary = ("Counted descriptions. Each entry uses its own shape selector." if rule.id == GAD else
                        "One raw shape octet followed by the exact description given by BOUNDARY.")
    elif rule.id == LENGTH:
        rule.summary = "Length excludes the shared header. Endpoints 1, 4, 5, 8 include SD at 4, 5 and 8."
    elif rule.id == SD:
        b, = rule.condition.bindings
        domain = b.expression.operand.integer_values
        assert list(domain) == [4, 8]
        domain.insert(1, 5)
        rule.summary = "SD occupies x+2 through x+4 at lengths 4, 5 and 8."
        rule.condition.context_description = rule.summary
    elif rule.id in TAIL_RULES:
        split_tail(rule, lib)
    elif rule.id == SUCI:
        imsi, nai = rule.condition.bindings
        assert imsi.field.field == "suci_imsi" and nai.field.field == "suci_nai"
        assert list(imsi.expression.operand.enum_values) == ["SUPI_FORMAT_IMSI"]
        imsi.scope = lib.NAS_CONDITION_SCOPE_ENCODE
        rx = rule.condition.bindings.add()
        rx.CopyFrom(imsi)
        rx.scope = lib.NAS_CONDITION_SCOPE_DECODE
        op = rx.expression.operand
        op.ClearField("enum_values")
        op.integer_values.extend([0, 4, 5, 6, 7])
        rule.summary = "Receive 4..7 as IMSI, preserving the raw ancestor. Send IMSI with 0. NAI uses 1..3."
        rule.condition.context_description = rule.summary
    elif rule.id == LAYOUT:
        # Specialize exactly the selected wrapper at its use, never the
        # component loop, standalone wrapper or another caller of either.
        slots = [s for s in rule.element_layout.steps
                 if s.field in {"packet_filter_identifiers", "packet_filters"}]
        assert len(slots) == 2
        for step in slots:
            assert not step.count_rule_id and step.element_layout_rule_id
            step.count_rule_id = COUNT
            step.notes = "Stop the outer list after the selected count. The local rule end remains a hard ceiling."
    elif rule.id == COUNT:
        # Cases 2 and 6 are constant zero. Retain the identifier list for 5.
        delete_ids, = [c for c in rule.count.cases if c.HasField("list_field")]
        delete_ids.min_count = 1
        add = rule.count.cases.add()
        add.when_enum_value.append("QOS_RULE_OPERATION_CODE_MODIFY_EXISTING_QOS_RULE_AND_ADD_PACKET_FILTERS")
        add.source = rule.count.default_source
        add.min_count = 1
        rule.summary = "Count bounds the chosen filter list before placement. Add and delete filters require 1..15."
    elif rule.id in (PRE, QFI):
        for b in rule.condition.bindings:
            expr = b.expression
            # Keep the existing Q => P test on both views of the same octet.
            target = expr if rule.id == PRE else expr.all_of.operands[0]
            op = target.operand
            create, *modify = op.enum_values
            assert create.endswith("_CREATE_NEW_QOS_RULE") and len(modify) == 4
            saved = type(op).FromString(op.SerializeToString())
            target.Clear()
            alternatives = target.any_of.operands
            required = alternatives.add().operand
            required.CopyFrom(saved)
            required.enum_values[:] = [create]
            guards = alternatives.add().all_of.operands
            allowed = guards.add().operand
            allowed.CopyFrom(saved)
            allowed.enum_values[:] = modify
            width = guards.add().operand
            width.kind = lib.NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS
            width.operator = lib.NAS_CONDITION_OPERATOR_IN
            width.integer_values.extend([1, 2] if rule.id == PRE else [2])
        rule.summary = ("Create requires both octets, delete forbids both. Modification uses the "
                        "exact trailer size at the counted-list end. QFI shares its octet and requires precedence.")
        rule.condition.context_description = rule.summary
    elif rule.id not in editions.PIN:
        raise ValueError(rule.id)
    return rule


def apply(data, source, lib):
    originals = {r.id: r for r in source if r.id in CHANGED}
    assert originals.keys() == CHANGED

    def substitute(match):
        key = match[1]
        if key not in CHANGED:
            return match[0]
        updated = amend(originals.pop(key), lib)
        return "  rules {\n" + text_format.MessageToString(updated, indent=4, as_utf8=True) + "  }"

    result = re.sub(r'^  rules \{\n    id: "([^"]+)"[\s\S]*?^  \}', substitute, data, flags=re.M)
    assert not originals
    return result


def verify(source, result, lib):
    changes = set()
    for before, after in zip(source, result, strict=True):
        assert before.id == after.id
        if before.SerializeToString() != after.SerializeToString():
            assert before.id in CHANGED and after == amend(before, lib), before.id
            changes.add(before.id)
    assert changes == CHANGED
    edition_only = editions.PIN.keys() - TV3.keys() - TV1 - {DURATION}
    assert len(changes) == 46+3+len(TAIL_RULES)+len(edition_only)
    print("NAS profile:", len(result)-len(changes),
          "unchanged payloads, 49 structured corrections, 4 summaries and", len(edition_only),
          "edition-only changes,", len(editions.PIN), "pinned references")
