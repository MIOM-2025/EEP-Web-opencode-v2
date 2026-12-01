package funkin.backend.shaders;

import openfl.Assets;

/**
 * Shader 工厂类 - 根据平台自动创建正确的 Shader 实例
 */
class ShaderFactory
{
	/**
	 * 创建自定义 shader
	 * Web 目标使用 WebShader (GLSL 300 es)，其他目标使用 FunkinShader
	 */
	public static function createCustomShader(name:String, ?vertPath:String, ?fragPath:String, glslVersion:String = null):Dynamic
	{
		#if html5
		// Web 目标：尝试加载 WebGL 兼容版本
		var webFragPath = Paths.webFragShader(name);
		var webVertPath = Paths.webVertShader(name);
		
		var fragCode = Assets.exists(webFragPath) ? Assets.getText(webFragPath) : null;
		var vertCode = Assets.exists(webVertPath) ? Assets.getText(webVertPath) : null;
		
		// 回退到标准路径
		if (fragCode == null && fragPath != null) {
			fragCode = Assets.exists(fragPath) ? Assets.getText(fragPath) : null;
		}
		if (fragCode == null) {
			fragCode = Assets.exists(Paths.fragShader(name)) ? Assets.getText(Paths.fragShader(name)) : null;
		}
		if (vertCode == null && vertPath != null) {
			vertCode = Assets.exists(vertPath) ? Assets.getText(vertPath) : null;
		}
		if (vertCode == null) {
			vertCode = Assets.exists(Paths.vertShader(name)) ? Assets.getText(Paths.vertShader(name)) : null;
		}
		
		if (fragCode != null || vertCode != null) {
			return new WebShader(fragCode, vertCode);
		}
		
		Logs.error('Web Shader "$name" couldn\'t be found.');
		return null;
		#else
		// 非 Web 目标：使用标准 CustomShader
		return new CustomShader(name, vertPath, fragPath, glslVersion);
		#end
	}
	
	/**
	 * 创建 Web 专用 shader（显式指定路径）
	 */
	#if html5
	public static function createWebShader(name:String, fragPath:String, vertPath:String):WebShader
	{
		var fragCode = Assets.exists(fragPath) ? Assets.getText(fragPath) : null;
		var vertCode = Assets.exists(vertPath) ? Assets.getText(vertPath) : null;
		
		if (fragCode == null && vertCode == null) {
			Logs.error('Web Shader "$name" couldn\'t be found.');
			return null;
		}
		
		return new WebShader(fragCode, vertCode);
	}
	#end
}