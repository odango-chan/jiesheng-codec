        v = ExtendedVlanPcpDeiComponent()
        emit(
            "E2 pcp_present unset",
            f"HasField={has_field(v, 'pcp_present')}",
            f"value={str(v.pcp_present).lower()}",
            f"PB={pb(v)}",
        )
        v.pcp_present = False
        emit(
            "E2 pcp_present false",
            f"HasField={has_field(v, 'pcp_present')}",
            f"value={str(v.pcp_present).lower()}",
            f"PB={pb(v)}",
        )
        copy = ExtendedVlanPcpDeiComponent.FromString(v.SerializeToString())
        emit(
            "E2 pcp_present false round-trip",
            f"HasField={has_field(copy, 'pcp_present')}",
            f"value={str(copy.pcp_present).lower()}",
            f"PB={pb(copy)}",
        )
        copy.ClearField("pcp_present")
        emit(
            "E2 pcp_present cleared",
            f"HasField={has_field(copy, 'pcp_present')}",
            f"value={str(copy.pcp_present).lower()}",
            f"PB={pb(copy)}",
        )
