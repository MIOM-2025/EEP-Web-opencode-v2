package funkin.backend.shaders;

import openfl.Assets;

/**
 * Class for custom shaders.
 *
 * To create one, create a `shaders` folder in your assets/mod folder, then add a file named `my-shader.frag` or/and `my-shader.vert`.
 *
 * Non-existent shaders will only load the default one, and throw a warning in the console.
 *
 * To access the shader's uniform variables, use `shader.variable`
 */
class CustomShader extends FunkinShader {
	public var path:String = "";

	/**
	 * Creates a new custom shader
	 * @param name Name of the frag and vert files.
	 * @param glslVersion GLSL version to use. Defaults to `120`.
	 */
	public function new(name:String, ?vertPath:String, ?fragPath:String, glslVersion:String = null) {
		if (glslVersion == null) glslVersion = Flags.DEFAULT_GLSL_VERSION;
		
		#if html5
		// Web 优先尝试加载 WebGL 兼容版本
		var webFragPath = "assets/shaders/web/$name.frag";
		var webVertPath = "assets/shaders/web/default.vert";
		
		var fragCode = Assets.exists(webFragPath) ? Assets.getText(webFragPath) : null;
		var vertCode = Assets.exists(webVertPath) ? Assets.getText(webVertPath) : null;
		
		// 回退到标准路径
		if (fragCode == null) {
			fragCode = Assets.exists(Paths.fragShader(name)) ? Assets.getText(Paths.fragShader(name)) : null;
		}
		if (vertCode == null) {
			vertCode = Assets.exists(Paths.vertShader(name)) ? Assets.getText(Paths.vertShader(name)) : null;
		}
		#else
		var fragShaderPath = fragPath != null ? fragPath : Paths.fragShader(name);
		var vertShaderPath = vertPath != null ? vertPath : Paths.vertShader(name);
		var fragCode = Assets.exists(fragShaderPath) ? Assets.getText(fragShaderPath) : null;
		var vertCode = Assets.exists(vertShaderPath) ? Assets.getText(vertShaderPath) : null;
		#end

		fileName = name;
		fragFileName = #if html5 webFragPath #else Paths.fragShader(name) #end;
		vertFileName = #if html5 webVertPath #else Paths.vertShader(name) #end;

		path = fragFileName + vertFileName;

		if (fragCode == null && vertCode == null)
			Logs.error('Shader "$name" couldn\'t be found.');

		super(fragCode, vertCode, glslVersion);
	}
	
	/**
	 * WebGL 专用构造函数，显式指定 shader 路径
	 */
	#if html5
	public function newWeb(name:String, fragPath:String, vertPath:String, glslVersion:String = null) {
		if (glslVersion == null) glslVersion = "300 es";
		
		var fragCode = Assets.exists(fragPath) ? Assets.getText(fragPath) : null;
		var vertCode = Assets.exists(vertPath) ? Assets.getText(vertPath) : null;

		fileName = name;
		fragFileName = fragPath;
		vertFileName = vertPath;

		path = fragPath + vertPath;

		if (fragCode == null && vertCode == null)
			Logs.error('Web Shader "$name" couldn\'t be found.');

		super(fragCode, vertCode, glslVersion);
	}
	#end
}