extends TlcMessageDialog

func _init() -> void:
	box_layer = Rr1Assets.DIALOG_BOX_LAYER
	box_position = Rr1Assets.DIALOG_BOX_POSITION
	message_layer = Rr1Assets.DIALOG_MESSAGE_LAYER
	message_position = Rr1Assets.DIALOG_MESSAGE_POSITION
	ok_hotspot = Rr1Assets.DIALOG_OK_HOTSPOT
	cancel_hotspot = Rr1Assets.DIALOG_CANCEL_HOTSPOT

func enter() -> void:
	box_key = Rr1Assets.DIALOG_BOX_CANCEL_OK if has_cancel else Rr1Assets.DIALOG_BOX_OK
	super()
