package funkin.backend.shaders;

/**
 * shader 编译错误的位置信息。
 *
 * FunkinShader / WebShader 都会用它，但本项目固定的 openfl 版本里没有这个类型
 * （较新的 openfl 才有），所以在这里补上。
 *
 * 注意构造参数顺序：调用点统一写的是 (matched(2), matched(1), 消息)，
 * 而几个错误正则里 matched(1) 是行、matched(2) 是列，所以这里第一个参数是列。
 */
class ShaderErrorPosition {
	public var line:Int;
	public var column:Int;
	public var message:String;

	public function new(column:Dynamic, line:Dynamic, message:String) {
		this.column = column == null ? 0 : Std.parseInt(Std.string(column));
		this.line = line == null ? 0 : Std.parseInt(Std.string(line));
		this.message = message;
	}

	public function toString():String {
		return 'ShaderErrorPosition(line=' + line + ', column=' + column + ', ' + message + ')';
	}
}
