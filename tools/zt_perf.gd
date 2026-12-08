extends SceneTree
# 实测奶酪争霸 3D 场景的渲染开销：打开 zt_arena.tscn，热身后逐帧读取 Godot 的 Performance 监视器。
# 用法（图形运行，渲染器沿用项目设置 Mobile）：
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script res://tools/zt_perf.gd -- --mode=cheese --stage=1 [--perf-frames=300] [--perf-warm=90]
# 输出以 ZTPERF 开头，最后一行是 JSON。不改游戏本身，只读数据。

var warm: int = 90
var frames: int = 300
var n: int = 0
var last_us: int = 0
var samples: Dictionary = {"prims": [], "draws": [], "objs": [], "ms": [], "draws_main": [], "draws_shadow": [], "prims_main": [], "prims_shadow": []}
var vmem: Array = []
var tex_mem: Array = []
var buf_mem: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-frames="):
			frames = int(a.substr(14))
		elif a.begins_with("--perf-warm="):
			warm = int(a.substr(12))
		elif a.begins_with("--perf-lod="):
			# 只用于实验：整个视口的 LOD 切换阈值（像素），默认 1
			root.mesh_lod_threshold = float(a.substr(11))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	change_scene_to_file("res://zt_arena.tscn")


func _process(_dt: float) -> bool:
	n += 1
	var now: int = Time.get_ticks_usec()
	if n > warm:
		samples["prims"].append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		samples["draws"].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		samples["objs"].append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		samples["ms"].append(float(now - last_us) / 1000.0)
		# 同一帧拆开看：主画面和方向光阴影各画了多少次、多少面
		var vp: RID = root.get_viewport_rid()
		samples["draws_main"].append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		samples["draws_shadow"].append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		samples["prims_main"].append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		samples["prims_shadow"].append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		vmem.append(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		tex_mem.append(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
		buf_mem.append(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED))
	last_us = now
	if n == warm:
		_scene_stats()
	if n >= warm + frames:
		_report()
		return true
	return false


func _scene_stats() -> void:
	# 场景里实际挂着的网格：实例数、去重后的 Mesh 资源数、LOD0 总三角形（不受视锥和 LOD 影响）
	var root: Node = current_scene
	if root == null:
		return
	var inst: int = 0
	var tris: int = 0
	var uniq: Dictionary = {}
	var mm_inst: int = 0
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		inst += 1
		uniq[mi.mesh.get_rid()] = true
		tris += _mesh_tris(mi.mesh)
	for mn in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = mn
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var cnt: int = mmi.multimesh.visible_instance_count if mmi.multimesh.visible_instance_count >= 0 else mmi.multimesh.instance_count
		mm_inst += cnt
		uniq[mmi.multimesh.mesh.get_rid()] = true
		tris += _mesh_tris(mmi.multimesh.mesh) * cnt
	if OS.get_cmdline_user_args().has("--perf-list"):
		for mn in root.find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = mn
			if not gi.is_visible_in_tree():
				continue
			var mesh: Mesh = null
			if gi is MeshInstance3D:
				mesh = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			print("ZTPERF item %s %s parent=%s surf=%d shadow=%d" % [gi.get_class(), gi.name, gi.get_parent().name, mesh.get_surface_count() if mesh != null else -1, gi.cast_shadow])
	print("ZTPERF scene mesh_instances=%d multimesh_instances=%d unique_meshes=%d lod0_triangles=%d" % [inst, mm_inst, uniq.size(), tris])


func _mesh_tris(m: Mesh) -> int:
	var t: int = 0
	for s in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			t += idx.size() / 3
		else:
			t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func _stat(a: Array) -> Dictionary:
	var s: Array = a.duplicate()
	s.sort()
	var sum: float = 0.0
	for v in s:
		sum += float(v)
	return {"avg": sum / maxf(1.0, float(s.size())), "min": s[0], "max": s[s.size() - 1], "p50": s[s.size() / 2], "p95": s[int(float(s.size()) * 0.95)]}


func _report() -> void:
	var out: Dictionary = {}
	for k in samples.keys():
		out[k] = _stat(samples[k])
	out["video_mem_mb"] = float(vmem[vmem.size() - 1]) / 1048576.0
	out["texture_mem_mb"] = float(tex_mem[tex_mem.size() - 1]) / 1048576.0
	out["buffer_mem_mb"] = float(buf_mem[buf_mem.size() - 1]) / 1048576.0
	out["fps_avg"] = 1000.0 / float(out["ms"]["avg"])
	out["adapter"] = RenderingServer.get_video_adapter_name()
	out["method"] = str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	out["frames"] = frames
	print("ZTPERF split draws main=%.1f shadow=%.1f | prims main=%.0f shadow=%.0f" % [out["draws_main"]["avg"], out["draws_shadow"]["avg"], out["prims_main"]["avg"], out["prims_shadow"]["avg"]])
	print("ZTPERF prims avg=%.0f max=%.0f | draws avg=%.1f max=%.0f | objs avg=%.1f | frame_ms avg=%.2f p95=%.2f | vmem=%.1fMB tex=%.1fMB buf=%.1fMB" % [
		out["prims"]["avg"], out["prims"]["max"], out["draws"]["avg"], out["draws"]["max"], out["objs"]["avg"],
		out["ms"]["avg"], out["ms"]["p95"], out["video_mem_mb"], out["texture_mem_mb"], out["buffer_mem_mb"]])
	print("ZTPERF json " + JSON.stringify(out))
