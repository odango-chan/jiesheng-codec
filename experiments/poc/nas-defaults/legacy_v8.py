"""Only this adapter knows the historical discriminator kind names."""
KIND={
    'AdditionalParameter.value':'ADDITIONAL_PARAMETER_CONTAINER_ID',
    'Ipv4v6ConnectionInformation.ipv6_address_or_prefix':'IPV6_ADDRESS_OR_PREFIX',
    'Ipv6ConnectionInformation.ipv6_address_or_prefix':'IPV6_ADDRESS_OR_PREFIX',
    'MulticastMbsSessionInformation.multicast_mbs_session_id':'MULTICAST_MBS_SESSION_ID_TYPE',
    'Non3gppDevice.connection_information':'NON_3GPP_PDU_SESSION_TYPE',
    'PacketFilterComponent.component':'PACKET_FILTER_COMPONENT_TYPE',
    'QosFlowParameter.value':'QOS_FLOW_PARAMETER_ID',
    'ServiceLevelAaParameter.value':'SERVICE_LEVEL_AA_PARAMETER_TYPE',
    'ServiceLevelAaServerAddress.address':'SERVICE_LEVEL_AA_SERVER_ADDRESS_TYPE',
}
def project(groups,plan,keys,n):
    assert KIND.keys()<=groups.keys()
    for name,kind in KIND.items():
        group=groups[name]
        for f in group.fields:
            k=(group.containing_type.full_name,f.name)
            if k in keys:
                plan[k].update(code=keys[k],code_kind=n.NasDiscriminatorKind.Value('NAS_DISCRIMINATOR_KIND_'+kind))
    return plan
