package funkin.backend.shaders;

import flixel.graphics.FlxGraphic;
import funkin.backend.shaders.FunkinShader.ShaderErrorPosition;
import flixel.system.FlxAssets.FlxShader;
import flixel.util.FlxSignal.FlxTypedSignal;
import lime.utils.Float32Array;
import openfl.display.BitmapData;
import openfl.display.ShaderInput;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.display3D._internal.GLProgram;
import openfl.display3D._internal.GLShader;
import openfl.utils._internal.Log;

using StringTools;
@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.Program3D)
@:access(openfl.display.ShaderInput)
@:access(openfl.display.ShaderParameter)

/**
 * WebGL 300 es 专用 Shader 类
 * 直接使用现代 GLSL 语法（in/out, layout 等），不依赖 Flixel 模板系统
 */
class WebShader extends FlxShader {
	private static var FRAGMENT_SHADER = 0;
	private static var VERTEX_SHADER = 1;

	public var onGLUpdate:FlxTypedSignal<Void->Void> = new FlxTypedSignal<Void->Void>();
	public var onProcessGLData:FlxTypedSignal<(String, String)->Void> = new FlxTypedSignal<(String, String)->Void>();

	public var fileName:String = "WebShader";
	public var fragFileName:String = "WebShader";
	public var vertFileName:String = "WebShader";

	public var glslVer:String = "300 es";

	var glRawFragmentSource:String;
	var glRawVertexSource:String;

	public function new(fragSource:String, vertSource:String) {
		this.glFragmentSource = fragSource;
		this.glVertexSource = vertSource;
		super();
	}

	@:noCompletion private override function set_glFragmentSource(value:String):String {
		if (value == null) value = "";
		glRawFragmentSource = value;
		if (value != __glFragmentSource) {
			__glSourceDirty = true;
		}
		return __glFragmentSource = value;
	}

	@:noCompletion private override function set_glVertexSource(value:String):String {
		if (value == null) value = "";
		glRawVertexSource = value;
		if (value != __glVertexSource) {
			__glSourceDirty = true;
		}
		return __glVertexSource = value;
	}

	override function __updateGL():Void {
		onGLUpdate.dispatch();
		super.__updateGL();
	}

	@:noCompletion private override function __initGL():Void {
		if (__glSourceDirty || __paramBool == null)
		{
			__glSourceDirty = false;
			program = null;

			__inputBitmapData = new Array();
			__paramBool = new Array();
			__paramFloat = new Array();
			__paramInt = new Array();

			__processGLData(glVertexSource, "attribute");
			__processGLData(glVertexSource, "uniform");
			__processGLData(glFragmentSource, "uniform");
		}

		if (__context != null && program == null)
		{
			var gl = __context.gl;

			// WebGL 300 es: 直接使用源码，不添加前缀
			var vertex = "#version 300 es\n" + glVertexSource;
			var fragment = "#version 300 es\n" + glFragmentSource;

			var id = vertex + fragment;

			if (__context.__programs.exists(id))
			{
				program = __context.__programs.get(id);
			}
			else
			{
				program = cast gl.createProgram();
				untyped program.__glProgram = __createGLProgram(vertex, fragment);
				__context.__programs.set(id, program);
			}

			if (program != null)
			{
				glProgram = untyped program.__glProgram;

				for (input in __inputBitmapData) {
					if (input.__isUniform) {
						input.index = gl.getUniformLocation(glProgram, input.name);
					} else {
						input.index = gl.getAttribLocation(glProgram, input.name);
					}
				}

				for (parameter in __paramBool) {
					if (parameter.__isUniform) {
						parameter.index = gl.getUniformLocation(glProgram, parameter.name);
					} else {
						parameter.index = gl.getAttribLocation(glProgram, parameter.name);
					}
				}

				for (parameter in __paramFloat) {
					if (parameter.__isUniform) {
						parameter.index = gl.getUniformLocation(glProgram, parameter.name);
					} else {
						parameter.index = gl.getAttribLocation(glProgram, parameter.name);
					}
				}

				for (parameter in __paramInt) {
					if (parameter.__isUniform) {
						parameter.index = gl.getUniformLocation(glProgram, parameter.name);
					} else {
						parameter.index = gl.getAttribLocation(glProgram, parameter.name);
					}
				}
			}
		}
	}

	@:noCompletion private override function __createGLShader(source:String, type:Int):GLShader
	{
		var gl = __context.gl;

		var shader = gl.createShader(type);
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		var shaderInfoLog = gl.getShaderInfoLog(shader);
		var hasInfoLog = shaderInfoLog != null && StringTools.trim(shaderInfoLog) != "";
		var compileStatus = gl.getShaderParameter(shader, gl.COMPILE_STATUS);

		if (hasInfoLog || compileStatus == 0)
		{
			var isVertexShader = type == gl.VERTEX_SHADER;
			var messageBuf = new StringBuf();
			messageBuf.add((compileStatus == 0) ? "Error" : "Info");
			if(isVertexShader) {
				messageBuf.add(" compiling vertex shader");
				if(vertFileName != null && vertFileName.length > 0) {
					messageBuf.add(" (" + vertFileName + ")");
				}
			} else {
				messageBuf.add(" compiling fragment shader");
				if(fragFileName != null && fragFileName.length > 0) {
					messageBuf.add(" (" + fragFileName + ")");
				}
			}
			messageBuf.add("\n");
			var errorPositions = [];
			var regex = null;
			var tmp = shaderInfoLog;
			static var ERROR_POS_REGEX = ~/(\d+):(\d+): (.*)/g;
			static var ERROR_REGEX = ~/ERROR: (\d+):(\d+): (.*)/g;
			static var ERROR_REGEX_2 = ~/(\d+)\((\d+)\) : error ([^:]+): (.*)/g;

			if(shaderInfoLog.contains(" : error ")) {
				regex = ERROR_REGEX_2;
				while(regex.match(tmp)) {
					errorPositions.push(new ShaderErrorPosition(regex.matched(2), regex.matched(1), regex.matched(4)));
					tmp = regex.matchedRight();
				}
			} else if(shaderInfoLog.contains("ERROR: ")) {
				regex = ERROR_REGEX;
				while(regex.match(tmp)) {
					errorPositions.push(new ShaderErrorPosition(regex.matched(2), regex.matched(1), regex.matched(3)));
					tmp = regex.matchedRight();
				}
			} else {
				regex = ERROR_POS_REGEX;
				while(regex.match(tmp)) {
					errorPositions.push(new ShaderErrorPosition(regex.matched(2), regex.matched(1), regex.matched(3)));
					tmp = regex.matchedRight();
				}
			}
			var splitSource = source.split("\n");
			for(error in errorPositions) {
				messageBuf.add("ERROR: Line: " + error.line);
				if(error.column > 0) {
					messageBuf.add(", Column: " + error.column);
				}
				messageBuf.add(", " + error.message);
				if(error.line < splitSource.length) {
					messageBuf.add("\nLine: ");
					messageBuf.add(splitSource[error.line-1].trim());
				}
				messageBuf.add("\n\n");
			}
			var hasErrorPosition = errorPositions.length > 0;
			if(hasErrorPosition) {
				messageBuf.add("Raw shader info log:\n");
			}
			messageBuf.add(shaderInfoLog);
			messageBuf.add("\n");
			messageBuf.add(source);

			var message = messageBuf.toString();
			if (compileStatus == 0)
			{
				Log.error(message);
			}
			else if (hasInfoLog) Log.debug(message);
		}

		return shader;
	}

	@:noCompletion private override function __createGLProgram(vertexSource:String, fragmentSource:String):GLProgram
	{
		var program:GLProgram = null;
		try
		{
			var gl = __context.gl;

			var vertexShader = __createGLShader(vertexSource, gl.VERTEX_SHADER);
			var fragmentShader = __createGLShader(fragmentSource, gl.FRAGMENT_SHADER);

			program = cast gl.createProgram();

			// 绑定 attribute location
			for (param in __paramFloat)
			{
				if (param.name.indexOf("Position") > -1 && StringTools.startsWith(param.name, "a"))
				{
					gl.bindAttribLocation(program, 0, param.name);
					break;
				}
			}

			gl.attachShader(program, vertexShader);
			gl.attachShader(program, fragmentShader);
			gl.linkProgram(program);

			if (gl.getProgramParameter(program, gl.LINK_STATUS) == 0)
			{
				var messageBuf = new StringBuf();
				messageBuf.add("Unable to initialize the shader program");
				messageBuf.add("\n");
				messageBuf.add(gl.getProgramInfoLog(program));
				var message = messageBuf.toString();
				Log.error(message);
			}
		}
		catch (error:Dynamic)
		{
			Log.error('Failed to compile shader ${fileName}: ${Std.string(error)}');
		}
		return program;
	}

	var __cancelNextProcessGLData:Bool = false;
	@:noCompletion private override function __processGLData(source:String, storageType:String):Void
	{
		onProcessGLData.dispatch(source, storageType);
		if (__cancelNextProcessGLData != (__cancelNextProcessGLData = false))
			return;
		var lastMatch = 0, position, regex, name, type;

		if (storageType == "uniform")
		{
			// WebGL 300 es: 匹配 uniform 和 layout 限定符
			regex = ~/uniform\s+(?:layout\s*\([^)]*\)\s*)?([A-Za-z0-9_]+)\s+([A-Za-z0-9_]+)/;
		}
		else
		{
			// 匹配 in/attribute
			regex = ~/(?:in|attribute)\s+(?:layout\s*\([^)]*\)\s*)?([A-Za-z0-9_]+)\s+([A-Za-z0-9_]+)/;
		}

		while (regex.matchSub(source, lastMatch))
		{
			type = regex.matched(1);
			name = regex.matched(2);

			if (StringTools.startsWith(name, "gl_"))
			{
				continue;
			}

			var isUniform = (storageType == "uniform");
			registerParameter(name, type, isUniform);

			position = regex.matchedPos();
			lastMatch = position.pos + position.len;
		}
	}

	function registerParameter(name:String, type:String, isUniform:Bool):Void
	{
		if (StringTools.startsWith(type, "sampler"))
		{
			var input = new ShaderInput<BitmapData>();
			input.name = name;
			input.__isUniform = isUniform;
			__inputBitmapData.push(input);

			switch (name)
			{
				case "uTexture", "bitmap":
					__bitmap = input;
				default:
			}

			Reflect.setField(__data, name, input);
			try{Reflect.setField(this, name, input);} catch(e) {}
		}
		else if (!Reflect.hasField(__data, name) || Reflect.field(__data, name) == null)
		{
			var parameterType:ShaderParameterType = switch (type.toLowerCase())
			{
				case "bool": BOOL;
				case "double", "float": FLOAT;
				case "int", "uint": INT;
				case "bvec2": BOOL2;
				case "bvec3": BOOL3;
				case "bvec4": BOOL4;
				case "ivec2", "uvec2": INT2;
				case "ivec3", "uvec3": INT3;
				case "ivec4", "uvec4": INT4;
				case "vec2", "dvec2": FLOAT2;
				case "vec3", "dvec3": FLOAT3;
				case "vec4", "dvec4": FLOAT4;
				case "mat2", "mat2x2": MATRIX2X2;
				case "mat2x3": MATRIX2X3;
				case "mat2x4": MATRIX2X4;
				case "mat3x2": MATRIX3X2;
				case "mat3", "mat3x3": MATRIX3X3;
				case "mat3x4": MATRIX3X4;
				case "mat4x2": MATRIX4X2;
				case "mat4x3": MATRIX4X3;
				case "mat4", "mat4x4": MATRIX4X4;
				default: null;
			}

			if (parameterType == null) return;

			var length = switch (parameterType)
			{
				case BOOL2, INT2, FLOAT2: 2;
				case BOOL3, INT3, FLOAT3: 3;
				case BOOL4, INT4, FLOAT4, MATRIX2X2: 4;
				case MATRIX3X3: 9;
				case MATRIX4X4: 16;
				default: 1;
			}

			var arrayLength = switch (parameterType)
			{
				case MATRIX2X2: 2;
				case MATRIX3X3: 3;
				case MATRIX4X4: 4;
				default: 1;
			}

			switch (parameterType)
			{
				case BOOL, BOOL2, BOOL3, BOOL4:
					var parameter = new ShaderParameter<Bool>();
					parameter.name = name;
					parameter.type = parameterType;
					parameter.__arrayLength = arrayLength;
					parameter.__isBool = true;
					parameter.__isUniform = isUniform;
					parameter.__length = length;
					__paramBool.push(parameter);
					Reflect.setField(__data, name, parameter);
					try{Reflect.setField(this, name, parameter);} catch(e) {}

				case INT, INT2, INT3, INT4:
					var parameter = new ShaderParameter<Int>();
					parameter.name = name;
					parameter.type = parameterType;
					parameter.__arrayLength = arrayLength;
					parameter.__isInt = true;
					parameter.__isUniform = isUniform;
					parameter.__length = length;
					__paramInt.push(parameter);
					Reflect.setField(__data, name, parameter);
					try{Reflect.setField(this, name, parameter);} catch(e) {}

				default:
					var parameter = new ShaderParameter<Float>();
					parameter.name = name;
					parameter.type = parameterType;
					parameter.__arrayLength = arrayLength;
					#if lime
					if (arrayLength > 0) parameter.__uniformMatrix = new Float32Array(arrayLength * arrayLength);
					#end
					parameter.__isFloat = true;
					parameter.__isUniform = isUniform;
					parameter.__length = length;
					__paramFloat.push(parameter);

					Reflect.setField(__data, name, parameter);
					try{Reflect.setField(this, name, parameter);} catch(e) {}
			}
		}
	}
}