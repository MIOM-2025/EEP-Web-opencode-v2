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
		// 仍然拿不到片元时，给一个中性直通片元。
		// 绝不能让它落到 flixel 的默认模板（GLSL 1.0 的 fragHeader，用 varying），
		// 否则会和现代的顶点着色器(default.vert)混用：片元缺 #version/precision，
		// 整条渲染管线编译失败，画面全透明。
		if (fragCode == null) {
			trace("[CNE-SHADER] 着色器 " + name + " 没有可用片元，改用直通");
			fragCode = "#version 300 es\nprecision highp float;\nuniform sampler2D openfl_Texture;\nuniform vec4 _camSize;\nin vec2 openfl_TextureCoordv;\nout vec4 fragColor;\nvoid main() { fragColor = texture(openfl_Texture, openfl_TextureCoordv + _camSize.xy * 0.0); }\n";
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
	public static function createWeb(name:String, fragPath:String, vertPath:String, glslVersion:String = null):CustomShader {
		return new CustomShader(name, vertPath, fragPath, glslVersion);
	}
	#end
}