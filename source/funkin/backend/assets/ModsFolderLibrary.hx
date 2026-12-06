package funkin.backend.assets;

import openfl.utils.AssetLibrary;
import lime.media.AudioBuffer;
import lime.graphics.Image;
import lime.text.Font;
import lime.utils.Bytes;

#if MOD_SUPPORT
#if sys
import sys.FileStat;
#end
#if sys
import sys.FileSystem;
#end
#end

using StringTools;

class ModsFolderLibrary extends AssetLibrary implements IModsAssetLibrary {
	public var basePath:String;
	public var modName:String;
	public var libName:String;
	//public var useImageCache:Bool = true;
	public var prefix = 'assets/';

	public function new(basePath:String, libName:String, ?modName:String) {
		this.basePath = basePath;
		this.libName = libName;
		this.prefix = 'assets/$libName/';
		this.modName = modName == null ? libName : modName;
		super();
	}

	function toString():String {
		return '(ModsFolderLibrary: $modName)';
	}

	#if MOD_SUPPORT
	private var editedTimes:Map<String, Float> = [];
	public var _parsedAsset:String = null;

	/**
	 * web 下没有文件系统，改用页面注入的内存磁盘：
	 *   window.__CNE_ALL      —— 全部资源路径（构建时扫描产物生成）
	 *   window.__CNE_FS_MAP   —— 已拉成 blob 的资源
	 *   window.__CNE_FS_IMAGES—— 已解码完成的 <img>（同步建 BitmapData 要用）
	 */
	#if html5
	static function __fsAll():Dynamic
		return untyped js.Browser.window.__CNE_ALL;

	static function __fsHas(path:String):Bool {
		var all:Dynamic = __fsAll();
		if (all == null) return false;
		return Reflect.field(all, path) != null;
	}

	static function __fsKeys():Array<String> {
		var all:Dynamic = __fsAll();
		if (all == null) return [];
		return Reflect.fields(all);
	}
	#end

	/** 资源的修改时间：web 上没有文件系统，返回 0（缓存永不过期即可） */
	static function __editedTime(path:String):Float {
		#if sys
		return FileSystem.stat(path).mtime.getTime();
		#else
		return 0;
		#end
	}

	public function getEditedTime(asset:String):Null<Float> {
		return editedTimes[asset];
	}

	public override function getAudioBuffer(id:String):AudioBuffer {
		#if html5
		// web：走 openfl/utils/Assets.hx 的内存磁盘兜底，这里不直接读文件
		return null;
		#end
		if (!exists(id, "SOUND"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = __editedTime(path);
		var e = AudioBuffer.fromFile(path);
		// LimeAssets.cache.audio.set('$libName:$id', e);
		return e;
	}

	public override function getBytes(id:String):Bytes {
		#if html5
		// web：走 openfl/utils/Assets.hx 的内存磁盘兜底，这里不直接读文件
		return null;
		#end
		if (!exists(id, "BINARY"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = __editedTime(path);
		var e = Bytes.fromFile(path);
		return e;
	}

	public override function getFont(id:String):Font {
		#if html5
		// web：走 openfl/utils/Assets.hx 的内存磁盘兜底，这里不直接读文件
		return null;
		#end
		if (!exists(id, "FONT"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = __editedTime(path);
		return ModsFolder.registerFont(Font.fromFile(path));
	}

	public override function getImage(id:String):Image {
		#if html5
		// web：走 openfl/utils/Assets.hx 的内存磁盘兜底，这里不直接读文件
		return null;
		#end
		if (!exists(id, "IMAGE"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = __editedTime(path);

		var e = Image.fromFile(path);
		return e;
	}

	public override function getPath(id:String):String {
		if (!__parseAsset(id)) return null;
		return getAssetPath();
	}

	public inline function getFolders(folder:String):Array<String>
		return __getFiles(folder, true);

	public inline function getFiles(folder:String):Array<String>
		return __getFiles(folder, false);

	public function __getFiles(folder:String, folders:Bool = false) {
		if (!folder.endsWith("/")) folder += "/";
		if (!__parseAsset(folder)) return [];
		var path = getAssetPath();
		#if html5
		// web：没有目录可读，从内存磁盘的路径集合里推导
		var base = path;
		if (!base.endsWith("/")) base += "/";
		var result:Array<String> = [];
		var seen = new Map<String, Bool>();
		for (k in __fsKeys()) {
			if (!k.startsWith(base)) continue;
			var rest = k.substr(base.length);
			if (rest == "") continue;
			var slash = rest.indexOf("/");
			var name = slash < 0 ? rest : rest.substr(0, slash);
			var isFolder = slash >= 0;
			if (isFolder == folders && !seen.exists(name)) { seen.set(name, true); result.push(name); }
		}
		return result;
		#else
		try {
			var result:Array<String> = [];
			for(e in FileSystem.readDirectory(path))
				if (FileSystem.isDirectory('$path$e') == folders)
					result.push(e);
			return result;
		} catch(e) {
			// woops!!
		}
		return [];
		#end
	}

	public override function exists(asset:String, type:String):Bool {
		if(!__parseAsset(asset)) return false;
		#if html5
		var __p = getAssetPath();
		var __hit = __fsHas(__p);
		trace('[CNE-MODLIB] exists ' + asset + ' -> ' + __p + ' = ' + __hit);
		return __hit;
		#else
		return FileSystem.exists(getAssetPath());
		#end
	}

	private function getAssetPath() {
		return '$basePath/$_parsedAsset';
	}

	private function __isCacheValid(cache:Map<String, Dynamic>, asset:String, isLocalCache:Bool = false) {
		if (!editedTimes.exists(asset))
			return false;
		var editedTime = editedTimes[asset];
		if (editedTime == null || editedTime < __editedTime(getPath(asset))) {
			// destroy already existing to prevent memory leak!!!
			/*var asset = cache[asset];
			if (asset != null) {
				switch(Type.getClass(asset)) {
					case lime.graphics.Image:
						trace("getting rid of image cause replaced");
						cast(asset, lime.graphics.Image);
				}
			}*/
			return false;
		}

		if (!isLocalCache) asset = '$libName:$asset';

		return cache.exists(asset) && cache[asset] != null;
	}

	private function __parseAsset(asset:String):Bool {
		if (!asset.startsWith(prefix)) return false;
		_parsedAsset = asset.substr(prefix.length);
		if(ModsFolder.useLibFile) {
			var file = new haxe.io.Path(_parsedAsset);
			if(file.file.startsWith("LIB_")) {
				var library = file.file.substr(4);
				if(library != modName) return false;

				_parsedAsset = file.dir + "." + file.ext;
			}
		}
		return true;
	}
	#end

	// Backwards compat

	@:noCompletion public var folderPath(get, set):String;
	@:noCompletion private inline function get_folderPath():String {
		return basePath;
	}
	@:noCompletion private inline function set_folderPath(value:String):String {
		return basePath = value;
	}
}