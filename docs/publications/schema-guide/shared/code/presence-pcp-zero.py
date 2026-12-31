        v = ExtendedVlanPcpDeiComponent(pcp=0)
        emit(
            "E2 pcp zero only",
            f"HasField(pcp)={has_field(v, 'pcp')}",
            f"pcp={v.pcp}",
            f"HasField(pcp_present)={has_field(v, 'pcp_present')}",
            f"PB={pb(v)}",
        )
        v.pcp_present = False
        emit(
            "E2 pcp zero and false flag",
            f"HasField(pcp)={has_field(v, 'pcp')}",
            f"pcp={v.pcp}",
            f"HasField(pcp_present)={has_field(v, 'pcp_present')}",
            f"PB={pb(v)}",
        )
