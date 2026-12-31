        for value in (30, 0):
            m = FiveGsMobileIdentity()
            m.type_of_identity = 2
            m.guti_or_stmsi_fixed_bits = value
            emit(
                f"E3 guti_or_stmsi_fixed_bits={value}",
                f"HasField={has_field(m, 'guti_or_stmsi_fixed_bits')}",
                f"PB={pb(m)}",
            )
