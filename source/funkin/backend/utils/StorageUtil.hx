package funkin.backend.utils;

#if html5
import js.Browser;
import js.html.IDBDatabase;
import js.html.IDBObjectStore;
import js.html.IDBTransaction;
import js.html.IDBRequest;
import js.html.IDBOpenDBRequest;
#end

/**
 * Web 兼容的存储工具类
 * HTML5 使用 IndexedDB，其他平台使用原生文件系统
 */
class StorageUtil
{
	#if html5
	private static var _db:IDBDatabase = null;
	private static var _dbReady:Bool = false;
	private static var _initPromise:Dynamic = null;
	
	/**
	 * 初始化 IndexedDB
	 */
	public static function init():Void
	{
		if (_dbReady) return;
		
		_initPromise = new js.html.Promise(function(resolve, reject) {
			var request = Browser.window.indexedDB.open("EEP_Storage", 1);
			
			request.onupgradeneeded = function(event) {
				var db = request.result;
				if (!db.objectStoreNames.contains("files")) {
					db.createObjectStore("files");
				}
			};
			
			request.onsuccess = function(event) {
				_db = request.result;
				_dbReady = true;
				resolve(null);
			};
			
			request.onerror = function(event) {
				trace("IndexedDB init failed: " + request.error);
				reject(request.error);
			};
		});
	}
	
	/**
	 * 获取存储目录（Web 返回虚拟路径前缀）
	 */
	public static function getStorageDirectory(create:Bool = true):String
	{
		return "idb://";
	}
	
	/**
	 * 检查文件是否存在
	 */
	public static function exists(path:String):Bool
	{
		if (!path.startsWith("idb://")) return false;
		var key = path.substr(6);
		// 同步检查不适用 IndexedDB，返回 false 让上层用异步方式
		return false;
	}
	
	/**
	 * 异步读取文件内容
	 */
	public static function readFileAsync(path:String):Dynamic
	{
		if (!path.startsWith("idb://")) return js.html.Promise.reject("Invalid path");
		
		var key = path.substr(6);
		return new js.html.Promise(function(resolve, reject) {
			ensureDB().then(function(_) {
				var transaction = _db.transaction(["files"], "readonly");
				var store = transaction.objectStore("files");
				var request = store.get(key);
				
				request.onsuccess = function(event) {
					if (request.result != null) {
						resolve(request.result);
					} else {
						resolve(null);
					}
				};
				
				request.onerror = function(event) {
					reject(request.error);
				};
			}, reject);
		});
	}
	
	/**
	 * 异步写入文件
	 */
	public static function writeFileAsync(path:String, content:Dynamic):Dynamic
	{
		if (!path.startsWith("idb://")) return js.html.Promise.reject("Invalid path");
		
		var key = path.substr(6);
		return new js.html.Promise(function(resolve, reject) {
			ensureDB().then(function(_) {
				var transaction = _db.transaction(["files"], "readwrite");
				var store = transaction.objectStore("files");
				var request = store.put(content, key);
				
				request.onsuccess = function(event) {
					resolve(true);
				};
				
				request.onerror = function(event) {
					reject(request.error);
				};
			}, reject);
		});
	}
	
	/**
	 * 异步删除文件
	 */
	public static function deleteFileAsync(path:String):Dynamic
	{
		if (!path.startsWith("idb://")) return js.html.Promise.reject("Invalid path");
		
		var key = path.substr(6);
		return new js.html.Promise(function(resolve, reject) {
			ensureDB().then(function(_) {
				var transaction = _db.transaction(["files"], "readwrite");
				var store = transaction.objectStore("files");
				var request = store.delete(key);
				
				request.onsuccess = function(event) {
					resolve(true);
				};
				
				request.onerror = function(event) {
					reject(request.error);
				};
			}, reject);
		});
	}
	
	/**
	 * 列出目录下的文件
	 */
	public static function listDirectoryAsync(path:String):Dynamic
	{
		if (!path.startsWith("idb://")) return js.html.Promise.reject("Invalid path");
		
		var prefix = path.substr(6);
		if (prefix != "" && !prefix.endsWith("/")) prefix += "/";
		
		return new js.html.Promise(function(resolve, reject) {
			ensureDB().then(function(_) {
				var transaction = _db.transaction(["files"], "readonly");
				var store = transaction.objectStore("files");
				var request = store.getAllKeys();
				
				request.onsuccess = function(event) {
					var keys:Array<String> = request.result;
					var filtered = keys.filter(function(k) {
						return k.startsWith(prefix);
					}).map(function(k) {
						return k.substr(prefix.length);
					});
					resolve(filtered);
				};
				
				request.onerror = function(event) {
					reject(request.error);
				};
			}, reject);
		});
	}
	
	static function ensureDB():Dynamic
	{
		if (_dbReady && _db != null) {
			return js.html.Promise.resolve(null);
		}
		
		if (_initPromise != null) {
			return _initPromise;
		}
		
		return js.html.Promise.reject("IndexedDB not initialized");
	}
	
	// 同步版本（返回 null，实际应使用异步版本）
	public static function readFile(path:String):String
	{
		trace("Warning: StorageUtil.readFile is async on Web, use readFileAsync");
		return null;
	}
	
	public static function writeFile(path:String, content:String):Void
	{
		trace("Warning: StorageUtil.writeFile is async on Web, use writeFileAsync");
	}
	
	#else
	
	#if sys
	import sys.io.File;
	import sys.FileSystem;
	#end
	
	/**
	 * 获取存储目录
	 */
	public static function getStorageDirectory(create:Bool = true):String
	{
		#if mobile
		#if android
		import android.content.Context;
		import android.os.Environment;
		
		var context = lime.system.JNI.createContext();
		var dir = context.getExternalFilesDir(null);
		if (dir != null) {
			return dir.getAbsolutePath() + "/";
		}
		#end
		#end
		
		#if sys
		var base = sys.FileSystem.fullPath(".") + "/";
		if (create && !sys.FileSystem.exists(base)) {
			sys.FileSystem.createDirectory(base);
		}
		return base;
		#else
		return "";
		#end
	}
	
	public static function exists(path:String):Bool
	{
		#if sys
		return sys.FileSystem.exists(path);
		#else
		return false;
		#end
	}
	
	public static function readFile(path:String):String
	{
		#if sys
		return sys.io.File.getContent(path);
		#else
		return null;
		#end
	}
	
	public static function writeFile(path:String, content:String):Void
	{
		#if sys
		sys.io.File.saveContent(path, content);
		#end
	}
	
	#if mobile
	/**
	 * 请求存储权限（移动端）
	 */
	public static function requestPermissions():Void
	{
		// Android 10+ 存储权限由系统处理，这里留空或根据需要实现
		#if android
		// 可在此添加 Android 权限请求逻辑
		#end
	}
	#end
	
	#end
}
