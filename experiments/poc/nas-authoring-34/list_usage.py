"""Consumer smoke test, using only public protoc-generated symbols."""
from nas_ies_pb2 import (PayloadContainerEntry, PartialTrackingAreaIdentityList,
                         ExtendedRejectedNssaiPartialList, SorTransparentContainer)
from nas_numbers_pb2 import Code4, Code8

entry = PayloadContainerEntry(
    payload_container_type=Code4.PAYLOAD_CONTAINER_TYPE_N1_SM_INFORMATION,
    payload_container_entry_contents=b"payload",
)
for i in range(15):
    extra = entry.optional_ies.add()
    extra.type_of_optional_ie = Code8.PAYLOAD_CONTAINER_OPTIONAL_IE_TYPE_PDU_SESSION_ID
    extra.ie_value = bytes([i])
    assert len(entry.optional_ies) == i + 1
del entry.optional_ies[1:]
assert entry.optional_ies[0].ie_value == bytes(1)

area = PartialTrackingAreaIdentityList()
group = area.non_consecutive_tac_list
group.tacs.add().tac.value = 10
group.tacs.add().tac.value = 12
assert area.WhichOneof("content") == "non_consecutive_tac_list"
area.consecutive_tac_list.first_tac.tac.value = 10
area.consecutive_tac_list.number_of_tais.value = 3
assert area.WhichOneof("content") == "consecutive_tac_list"

r = ExtendedRejectedNssaiPartialList()
r.with_back_off_timer.back_off_timer_value.value = 7
r.with_back_off_timer.rejected_snssais.add().sst.value = 1
s = SorTransparentContainer()
s.list_with_parameters.ack.value = False
s.list_with_parameters.plmn_id_and_access_technology_list.SetInParent()
assert s.list_with_parameters.ack.HasField("value")
assert s.list_with_parameters.HasField("plmn_id_and_access_technology_list")
assert s.WhichOneof("payload") == "list_with_parameters"
