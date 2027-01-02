extends "res://tools/snow/probes/pictures.gd"
func fx(n, out):
	if n is GPUParticles3D and n.get_parent().get_script()!=null and str(n.get_parent().get_script().resource_path).ends_with("snow_effects.gd"): out.append(n)
	for c in n.get_children(): fx(c,out)
func allfx():
	var o := []; fx(root,o); return o
func hide_ui(n):
	if n is CanvasLayer: n.visible=false
	if n is CanvasItem and n.get_parent()==root: n.visible=false
	for c in n.get_children(): hide_ui(c)
func measure(nm, kind):
	var o := []; fx(root,o)
	for n in o:
		n.layers = (1<<19) if str(n.process_material.scale_max>0.5)==str(kind=="powder") else (1<<18)
	RenderingServer.render_loop_enabled=true
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); im.srgb_to_linear() if false else null
	var s := 0.0; var hot := 0.0; var k := 0
	for y in range(0,im.get_height(),3): for x in range(0,im.get_width(),3):
		var v: float = im.get_pixel(x,y).srgb_to_linear().r/0.01; s+=v; hot=maxf(hot,v); k+=1
	print("OVER ",nm," ",kind," screens ",snappedf(s/k,0.01)," worst pixel ",snappedf(hot,0.1)," speed ",snappedf(car.linear_velocity.length()*3.6,1))
	RenderingServer.render_loop_enabled=false
func job_over():
	var e := Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color.BLACK; e.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	cam.environment=e; cam.cull_mask=1<<19
	var half: float = cl.point_at(520.0).width*0.5
	var fixed := false
	for c in [["road",0.0,0.0,25.0,0.0],["road drift",0.0,0.0,25.0,0.6],["bank along",half+0.6,0.0,25.0,0.0],["bank sideways",half+0.6,0.1,25.0,1.2]]:
		place(520.0,0,0,0); await run(50)
		if not fixed:
			var o := []; fx(root,o); print("OVER emitters ",o.size())
			var sh := Shader.new(); sh.code="shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled; void vertex(){ mat4 m=mat4(normalize(INV_VIEW_MATRIX[0]),normalize(INV_VIEW_MATRIX[1]),normalize(INV_VIEW_MATRIX[2]),MODEL_MATRIX[3]); float s=length(MODEL_MATRIX[0].xyz); MODELVIEW_MATRIX=VIEW_MATRIX*m*mat4(vec4(s,0,0,0),vec4(0,s,0,0),vec4(0,0,s,0),vec4(0,0,0,1)); } void fragment(){ ALBEDO=vec3(0.01); ALPHA=1.0; }"
			var mt := ShaderMaterial.new(); mt.shader=sh
			for n in o:
				n.material_override=mt; n.layers=1<<19
			fixed=true
		for n in allfx(): n.layers=1<<19
		place(520.0,c[1],c[2],c[3],c[4])
		RenderingServer.render_loop_enabled=true
		for i in 16:
			var f: Vector3 = -car.global_basis.z; var flat := Vector3(f.x,0,f.z).normalized()
			cam.global_position=car.global_position-flat*5.6+Vector3.UP*2.0; cam.look_at(car.global_position+flat*6+Vector3.UP*0.4); cam.make_current(); hide_ui(root)
			await process_frame
		RenderingServer.render_loop_enabled=false
		Engine.time_scale=0.0001
		await measure(c[0],"powder"); await measure(c[0],"spray")
		Engine.time_scale=1.0
