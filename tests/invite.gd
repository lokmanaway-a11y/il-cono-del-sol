extends SceneTree
const Invite = preload("res://net/invite.gd")
func _initialize():
	var url="https://test-local.trycloudflare.com"
	var link=Invite.make(url,"0_Ka-sumi")
	var data=Invite.parse(" "+link+"\n")
	if data.get("address")!=url or data.get("code")!="0_Ka-sumi":
		quit(1)
		return
	for bad in [link+"?a",link+"#b",link+"toolong",link.replace("trycloudflare.com","autre.fr"),link.replace("test-local","127.0.0.1"),Invite.PREFIX]:
		if not Invite.parse(bad).is_empty():
			quit(2)
			return
	print("Invitation et rejets OK")
	quit()
