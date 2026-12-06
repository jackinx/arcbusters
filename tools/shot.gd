extends SceneTree
## 개발용 스크린샷 — 실행 장면을 몇 프레임 돌린 뒤 PNG 로 저장한다.
## 사용: godot --path . -s tools/shot.gd -- <출력경로>

func _initialize() -> void:
	var out := "user://shot.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	var shots := 0
	if args.size() > 1:
		shots = int(args[1])
	for i in 20:
		await process_frame
	for s in shots:
		scene.call("_fire")
		for i in 4:
			await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("saved ", out)
	quit()
