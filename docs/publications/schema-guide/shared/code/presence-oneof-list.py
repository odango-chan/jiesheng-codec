        m = FiveGsMobileIdentity()
        m.type_of_identity = 0
        m.no_identity.SetInParent()
        emit(
            "E4 selected empty oneof",
            f"WhichOneof={m.WhichOneof('identity')}",
            f"HasField(no_identity)={has_field(m, 'no_identity')}",
            f"PB={pb(m)}",
        )
        m = FiveGsMobileIdentity()
        m.type_of_identity = 0
        emit(
            "E4 unselected oneof",
            f"WhichOneof={m.WhichOneof('identity')}",
            f"HasField(no_identity)={has_field(m, 'no_identity')}",
            f"PB={pb(m)}",
        )

        n = Nssai()
        emit(
            "E5 empty Nssai list",
            f"HasField={has_field(n, 'snssai_values')}",
            f"PB={pb(n)}",
        )
        n = Nssai()
        n.snssai_values.add()
        emit(
            "E5 one empty list element",
            f"HasField={has_field(n, 'snssai_values')}",
            f"PB={pb(n)}",
        )
