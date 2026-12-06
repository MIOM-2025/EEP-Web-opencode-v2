package funkin.backend.utils;

#if html5
import js.html.window;
import js.html.IDBDatabase;
import js.html.IDBObjectStore;
import js.html.IDBTransaction;
import js.html.Promise;
#end

/**
 * 虚拟文件系统抽象层
 * - HTML5: 使用 IndexedDB
 * - 其他平台: 使用真实文件系统
 * 统一接口，上层代码无需关心平台差异
 */
class VirtualFileSystem
{
	#if html5
	private static var _db:IDBDatabase = null;
	private static var _ready:Bool = false;
	private static var _initPromise:Promise<Dynamic> = null;
	
	public static function init():Promise<Dynamic>
	{
		if (_ready) return Promise.resolve(null);
		if (_initPromise != null) return _initPromise;
		
		_initPromise = new Promise(function(resolve, reject) {
			var request = window.indexedDB.open("EEP_VFS", 2);
			
			request.onupgradeneeded = function(event) {
				var db = request.result;
				if (!db.objectStoreNames.contains("files")) {
					var store = db.createObjectStore("files");
					// 创建索引用于目录查询
					store.createIndex("path", "path", { unique: false });
				}
			};
			
			request.onsuccess = function(event) {
				_db = request.result;
				_ready = true;
				resolve(null);
			};
			
			request.onerror = function(event) {
				trace("VFS IndexedDB init failed: " + request.error);
				reject(request.error);
			};
		});
		
		return _initPromise;
	}
	
	public static function existsSync(path:String):Bool
	{
		// 同步版本不可靠，返回 false 强制使用异步
		return false;
	}
	
	public static function exists(path:String):Promise<Bool>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var store = tx.objectStore("files");
				var req = store.get(path);
				req.onsuccess = function(_) {
					resolve(req.result != null);
				};
				req.onerror = function(_) { reject(req.error); };
			}).catchError(reject);
		});
	}
	
	public static function readText(path:String):Promise<String>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var store = tx.objectStore("files");
				var req = store.get(path);
				req.onsuccess = function(_) {
					resolve(req.result != null ? req.result : null);
				};
				req.onerror = function(_) { reject(req.error); };
			}).catchError(reject);
		});
	}
	
	public static function readBytes(path:String):Promise<Dynamic>
	{
		return readText(path); // 简化处理
	}
	
	public static function writeText(path:String, content:String):Promise<Dynamic>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readwrite");
				var store = tx.objectStore("files");
				var req = store.put({ path: path, data: content, time: Date.now() }, path);
				req.onsuccess = function(_) { resolve(true); };
				req.onerror = function(_) { reject(req.error); };
			}).catchError(reject);
		});
	}
	
	public static function writeBytes(path:String, bytes:Dynamic):Promise<Dynamic>
	{
		return writeText(path, bytes.toString());
	}
	
	public static function createDirectory(path:String):Promise<Dynamic>
	{
		// IndexedDB 不需要显式创建目录
		return Promise.resolve(true);
	}
	
	public static function deleteFile(path:String):Promise<Dynamic>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readwrite");
				var store = tx.objectStore("files");
				var req = store.delete(path);
				req.onsuccess = function(_) { resolve(true); };
				req.onerror = function(_) { reject(req.error); };
			}).catchError(reject);
		});
	}
	
	public static function listDirectory(path:String):Promise<Array<String>>
	{
		return new Promise(function(resolve, reject) {
			ensureReady().then(function(_) {
				var tx = _db.transaction(["files"], "readonly");
				var store = tx.objectStore("files");
				var index = store.index("path");
				var req = index.getAllKeys();
				req.onsuccess = function(_) {
					var keys:Array<String> = req.result;
					var prefix = path.endsWith("/") ? path : path + "/";
					var filtered = keys.filter(function(k) {
						return k.startsWith(prefix);
					}).map(function(k) {
						return k.substr(prefix.length).split("/")[0];
					});
					// 去重
										var uniq:Array<String> = [];
					for (k in filtered) if (!uniq.contains(k)) uniq.push(k);
					resolve(uniq);
				};
				req.onerror = function(_) { reject(req.error); };
			}).catchError(reject);
		});
	}
	
	public static function isDirectory(path:String):Promise<Bool>
	{
		return listDirectory(path).then(function(files) {
			return files.length > 0;
		});
	}
	
	static function ensureReady():Promise<Dynamic>
	{
		if (_ready && _db != null) return Promise.resolve(null);
		if (_initPromise != null) return _initPromise;
		return init();
	}
	
	#else
	
	#if sys
	import sys.FileSystem;
	import sys.io.File;
	#end
	
	public static function init():Dynamic
	{
		// 非 Web 平台无需初始化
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
		return Promise.resolve(existsSync(path));
	}
	
	public static function readText(path:String):Dynamic
	{
		#if sys
		return Promise.resolve(File.getContent(path));
		#else
		return Promise.resolve(null);
		#end
	}
	
	public static function readBytes(path:String):Dynamic
	{
		#if sys
		return Promise.resolve(File.getBytes(path));
		#else
		return Promise.resolve(null);
		#end
	}
	
	public static function writeText(path:String, content:String):Dynamic
	{
		#if sys
		if (!FileSystem.exists(Path.directory(path))) {
			FileSystem.createDirectory(Path.directory(path));
		}
		File.saveContent(path, content);
		return Promise.resolve(true);
		#else
		return Promise.resolve(false);
		#end
	}
	
	public static function writeBytes(path:String, bytes:Dynamic):Dynamic
	{
		#if sys
		if (!FileSystem.exists(Path.directory(path))) {
			FileSystem.createDirectory(Path.directory(path));
		}
		File.saveBytes(path, bytes);
		return Promise.resolve(true);
		#else
		return Promise.resolve(false);
		#end
	}
	
	public static function createDirectory(path:String):Dynamic
	{
		#if sys
		FileSystem.createDirectory(path);
		return Promise.resolve(true);
		#else
		return Promise.resolve(false);
		#end
	}
	
	public static function deleteFile(path:String):Dynamic
	{
		#if sys
		FileSystem.deleteFile(path);
		return Promise.resolve(true);
		#else
		return Promise.resolve(false);
		#end
	}
	
	public static function listDirectory(path:String):Dynamic
	{
		#if sys
		var files = FileSystem.readDirectory(path);
		return Promise.resolve(files == null ? [] : files);
		#else
		return Promise.resolve([]);
		#end
	}
	
	public static function isDirectory(path:String):Dynamic
	{
		#if sys
		return Promise.resolve(FileSystem.isDirectory(path));
		#else
		return Promise.resolve(false);
		#end
	}
	
	#end
}