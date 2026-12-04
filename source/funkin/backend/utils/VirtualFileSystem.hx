package funkin.backend.utils;

#if html5
import js.lib.Promise;
#end

#if sys
// 放在模块顶层：写在类体内部的 #else 分支里 Haxe 会报 Expected }。
import sys.FileSystem;
import sys.io.File;
#end

/**
 * 虚拟文件系统抽象层
 * - HTML5: 使用 IndexedDB（异步）
 * - 其他平台: 使用真实文件系统（同步）
 * 统一接口，上层代码无需关心平台差异。
 *
 * 注意：这个文件原先是把 JS 代码直接抄进 Haxe 的，
 * （Promise.catch / [...new Set()] / Date.now() 当时间戳等等），
 * 语法上根本编译不过。这里用合法 Haxe 重写，公开接口保持不变。
 */
class VirtualFileSystem
{
#if html5
	static var _db:Dynamic = null;
	static var _ready:Bool = false;
	static var _initPromise:Promise<Dynamic> = null;

	public static function init():Promise<Dynamic>
	{
		if (_ready) return Promise.resolve(null);
		if (_initPromise != null) return _initPromise;

		_initPromise = new Promise(function(resolve, reject) {
			var request = js.Browser.window.indexedDB.open("EEP_VFS", 2);

			request.onupgradeneeded = function(_) {
				var db = request.result;
				if (db.objectStoreNames != null && !db.objectStoreNames.contains("files"))
				{
					var store = db.createObjectStore("files");
					store.createIndex("path", "path", { unique: false });
				}
			};

			request.onsuccess = function(_) {
				_db = request.result;
				_ready = true;
				resolve(null);
			};

			request.onerror = function(_) {
				trace("VFS IndexedDB init failed: " + request.error);
				reject(request.error);
			};
		});

		return _initPromise;
	}

	static function ensureReady():Promise<Dynamic>
	{
		if (_ready && _db != null) return Promise.resolve(null);
		if (_initPromise != null) return _initPromise;
		return init();
	}

	/** IndexedDB 全是异步的，没有可靠的同步判断；一律 false，让调用方走异步接口。 */
	public static function existsSync(path:String):Bool
	{
		return false;
	}

	public static function exists(path:String):Promise<Bool>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var req = tx.objectStore("files").get(path);
				req.onsuccess = function(_) resolve(req.result != null);
				req.onerror = function(_) reject(req.error);
			}).catchError(function(e) reject(e));
		});
	}

	public static function readText(path:String):Promise<String>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var req = tx.objectStore("files").get(path);
				req.onsuccess = function(_) resolve(req.result != null ? req.result.data : null);
				req.onerror = function(_) reject(req.error);
			}).catchError(function(e) reject(e));
		});
	}

	public static function readBytes(path:String):Promise<Dynamic>
	{
		return readText(path); // 简化处理：内容按文本存，取回文本交给上层
	}

	public static function writeText(path:String, content:String):Promise<Dynamic>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readwrite");
				var req = tx.objectStore("files").put({ path: path, data: content, time: Date.now().getTime() }, path);
				req.onsuccess = function(_) resolve(true);
				req.onerror = function(_) reject(req.error);
			}).catchError(function(e) reject(e));
		});
	}

	public static function writeBytes(path:String, bytes:Dynamic):Promise<Dynamic>
	{
		return writeText(path, Std.string(bytes));
	}

	public static function createDirectory(path:String):Promise<Dynamic>
	{
		// IndexedDB 没有目录概念，path 只是 key 的前缀
		return Promise.resolve(true);
	}

	public static function deleteFile(path:String):Promise<Dynamic>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readwrite");
				var req = tx.objectStore("files").delete(path);
				req.onsuccess = function(_) resolve(true);
				req.onerror = function(_) reject(req.error);
			}).catchError(function(e) reject(e));
		});
	}

	public static function listDirectory(path:String):Promise<Array<String>>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var req = tx.objectStore("files").index("path").getAllKeys();
				req.onsuccess = function(_) {
					var keys:Array<String> = req.result;
					var prefix = StringTools.endsWith(path, "/") ? path : path + "/";
					var seen = new Map<String, Bool>();
					var out:Array<String> = [];
					for (k in keys)
					{
						if (!StringTools.startsWith(k, prefix)) continue;
						var name = StringTools.replace(k.substr(prefix.length), "\\", "/").split("/")[0];
						if (name == "" || seen.exists(name)) continue;
						seen.set(name, true);
						out.push(name);
					}
					resolve(out);
				};
				req.onerror = function(_) reject(req.error);
			}).catchError(function(e) reject(e));
		});
	}

	public static function isDirectory(path:String):Promise<Bool>
	{
		return listDirectory(path).then(function(files) return files.length > 0);
	}
#else

	/** 非 Web 平台无需初始化。返回 Dynamic 以避免在非 js 目标上引用 Promise。 */
	public static function init():Dynamic
	{
		return null;
	}

	public static function existsSync(path:String):Bool
	{
		#if sys
		return FileSystem.exists(path);
		#else
		return false;
		#end
	}

	public static function exists(path:String):Dynamic
	{
		return existsSync(path);
	}

	public static function readText(path:String):Dynamic
	{
		#if sys
		return File.getContent(path);
		#else
		return null;
		#end
	}

	public static function readBytes(path:String):Dynamic
	{
		#if sys
		return File.getBytes(path);
		#else
		return null;
		#end
	}

	public static function writeText(path:String, content:String):Dynamic
	{
		#if sys
		var dir = Path.directory(path);
		if (dir != "" && !FileSystem.exists(dir)) FileSystem.createDirectory(dir);
		File.saveContent(path, content);
		return true;
		#else
		return false;
		#end
	}

	public static function writeBytes(path:String, bytes:Dynamic):Dynamic
	{
		#if sys
		var dir = Path.directory(path);
		if (dir != "" && !FileSystem.exists(dir)) FileSystem.createDirectory(dir);
		File.saveBytes(path, bytes);
		return true;
		#else
		return false;
		#end
	}

	public static function createDirectory(path:String):Dynamic
	{
		#if sys
		if (!FileSystem.exists(path)) FileSystem.createDirectory(path);
		return true;
		#else
		return false;
		#end
	}

	public static function deleteFile(path:String):Dynamic
	{
		#if sys
		FileSystem.deleteFile(path);
		return true;
		#else
		return false;
		#end
	}

	public static function listDirectory(path:String):Dynamic
	{
		#if sys
		if (!FileSystem.exists(path)) return [];
		var files = FileSystem.readDirectory(path);
		return files == null ? [] : files;
		#else
		return [];
		#end
	}

	public static function isDirectory(path:String):Dynamic
	{
		#if sys
		return FileSystem.isDirectory(path);
		#else
		return false;
		#end
	}
#end
}
