package funkin.backend.scripting.events.gameplay;

// [web-exclude] 官方新增功能，依赖本项目 libs.xml 未引入的库 / web 下用不到；仅 web 构建排除，文件保留。
#if !web

final class BopZoomEvent extends CancellableEvent {
	/**
		Whether to use the zoomMultiplier property in the camera.
	**/
	public var useZoomMultiplier:Bool;

	/**
		If higher than this, the zoom will be skipped.
	**/
	public var maxZoomMultiplier:Float;

	/**
		The zoom's strength multiplier.
	**/
	public var zoomStrength:Float;
}
#end
