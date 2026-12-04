import haxe.macro.Context;

/**
 * 全项目语法扫描器（本地用，不进 CI 构建）。
 *
 * 用法：
 *   haxe -cp source -cp .github/scripts/syntax_scan --macro "SyntaxCheck.run('source')" --no-output
 *
 * 为什么要它：Haxe 碰到第一个语法错误就停，CI 一轮只能暴露一个。
 * 这个宏用 Context.getModule 逐个模块加载，能一次列出全部语法错误。
 * （import.hx 会误报 package 问题，忽略即可。）
 */
class SyntaxCheck {
	public static macro function run(dir:String) {
		var files = [];
		function walk(d:String) {
			if (!sys.FileSystem.exists(d) || !sys.FileSystem.isDirectory(d)) return;
			for (f in sys.FileSystem.readDirectory(d)) {
				var p = d + "/" + f;
				if (sys.FileSystem.isDirectory(p)) walk(p)
				else if (StringTools.endsWith(f, ".hx")) files.push(p);
			}
		}
		walk(dir);
		var pre = dir.length + 1;
		var bad = 0;
		for (f in files) {
			var mod = f.substr(pre);
			mod = mod.substr(0, mod.length - 3);
			mod = mod.split("/").join(".");
			try {
				Context.getModule(mod);
			} catch (e:Dynamic) {
				bad++;
				Sys.println("ERR: " + f + " :: " + Std.string(e));
			}
		}
		Sys.println("=== 共 " + files.length + " 个文件，" + bad + " 个报错 ===");
		return macro null;
	}
}
