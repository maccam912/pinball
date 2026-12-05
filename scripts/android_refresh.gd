extends RefCounted

## Android's Compatibility renderer uses EGL. Request the game's refresh rate on
## its window so a high-refresh panel can leave Android's default game mode.
static func apply(target_fps: int = 120) -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	if not activity:
		return
	var request := func() -> void:
		var display = activity.getWindowManager().getDefaultDisplay()
		var selected := 0.0
		var slowest := INF
		for rate: float in display.getSupportedRefreshRates():
			slowest = minf(slowest, rate)
			if rate <= target_fps + 0.5:
				selected = maxf(selected, rate)
		if selected <= 0.0:
			if is_inf(slowest):
				return
			selected = slowest
		var window = activity.getWindow()
		var attributes = window.getAttributes()
		# The Java bridge exposes methods and constants. Use the public field's
		# reflection setter for WindowManager.LayoutParams.preferredRefreshRate.
		var field = attributes.getClass().getField("preferredRefreshRate")
		field.setFloat(attributes, selected)
		window.setAttributes(attributes)
		print("Requested Android window refresh %.2f Hz" % selected)
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(request))
