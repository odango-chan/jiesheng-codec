        r = RegistrationRequest()
        emit(
            "E1 RegistrationRequest field 13 unset",
            f"HasField={has_field(r, 'non_current_native_nas_key_set_identifier')}",
            f"PB={pb(r)}",
        )
        r = RegistrationRequest()
        r.non_current_native_nas_key_set_identifier.SetInParent()
        emit(
            "E1 RegistrationRequest field 13 empty child",
            f"HasField={has_field(r, 'non_current_native_nas_key_set_identifier')}",
            f"PB={pb(r)}",
        )
        r = RegistrationRequest()
        r.non_current_native_nas_key_set_identifier.tsc = True
        r.non_current_native_nas_key_set_identifier.nas_key_set_identifier = 5
