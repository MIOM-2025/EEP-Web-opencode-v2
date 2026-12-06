package funkin.backend.assets;

import flixel.util.FlxSignal.FlxTypedSignal;
import flixel.util.typeLimit.OneOfTwo;
import haxe.io.Path;
import haxe.ds.StringMap;
import openfl.display.BitmapData;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;

#if (MOD_SUPPORT && !html5)
#if sys
import sys.FileSystem;
#end
#end

#if html5
import funkin.backend.utils.StorageUtil;
#end

using StringTools;
using funkin.backend.utils.BitmapUtil;
using flixel.util.FlxSpriteUtil;

class AssetsLibraryList extends AssetLibrary {
	
	var _onChange:FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

	public static var getCleanLibrary = ((obj:AssetLibrary) -> {
		#if (cpp || neko || hl)
		return cast(obj, AssetsLibraryList);
		#else
		return obj;
		#end
	});

	public function new()
	{
		super();
	}

	public static inline function getCleanLibraryFunc():AssetLibrary->AssetLibrary {
		return getCleanLibrary;
	}

	public var onListChange(get, never):FlxTypedSignal<String->Void>;
	public function get_onListChange():FlxTypedSignal<String->Void> {
		return _onChange;
	}

	/**
	 * List of libraries loaded by default (assets, data, etc.).
	 */
	public static var __defaultLibraries:Array<AssetLibrary> = [];

	/**
	 * List of all libraries loaded.
	 */
	public var libraries:Array<AssetLibrary> = [];

	/**
	 * Adds a library to the list.
	 */
	public function addLibrary(library:AssetLibrary)
	{
		if (libraries == null) libraries = [];
		if (!libraries.remove(library))
			libraries.push(library);
		onListChange.dispatch(getLibName(library));
	}

	/**
	 * Removes a library from the list.
	 */
	public function removeLibrary(library:AssetLibrary)
	{
		libraries.remove(library);
		onListChange.dispatch(getLibName(library));
	}

	/**
	 * Loads all default libraries.
	 */
	/**
	 * 注册默认资源库。
	 *
	 * 说明：原实现在 static 函数里调用实例方法 addLibrary，且依赖旧版 openfl 才有的
	 * AssetLibrary.name 字段，编译不过；而本项目里这个方法没有任何调用点
	 * （Main 里是 `Paths.assetsTree = new AssetsLibraryList()` 后自行 addLibrary）。
	 * 这里保留方法名但只清空/记录默认库，避免误用。
	 */
	public static function loadDefaultLibraries()
	{
		__defaultLibraries.resize(0);
	}
	public function unloadLibraries() {
		for(l in libraries) {
			if (l is AssetsLibraryList) l.unload();
			else l.unload();
		}
		libraries = [];
		__defaultLibraries = [];
	}

	@:keep public function loadModLibrary(library:AssetLibrary) {
		// 旧版 openfl 的 AssetLibrary 没有 name 字段，这里不再强行赋值
		// 旧版 openfl 的 AssetLibrary.onChange 签名不同，跳过监听
		addLibrary(library);
	}
	
	function onLibraryChange(name:String) {
		onListChange.dispatch(name);
	}

	/**
	 * Returns a list of all loaded libraries.
	 */
	public function getLibraries():Array<AssetLibrary>
		return libraries;

	/** 取库名：优先 name 字段（新版 openfl），否则退化为类名。 */
	static function getLibName(library:AssetLibrary):String {
		if (library == null) return null;
		final n:String = Reflect.field(library, "name");
		return n != null ? n : Std.string(library);
	}

	/**
	 * 列出某文件夹下的文件。
	 * 官方 API（本项目的精简版缺），从官方移植并按这里的 libraries 结构适配。
	 */
	public function getFiles(folder:String, ?source:Dynamic):Array<String> {
		var content:Array<String> = [];
		for (l in libraries) {
			final lib = getCleanLibrary(l);
			if (lib == null) continue;
			#if MOD_SUPPORT
			if (lib is IModsAssetLibrary) {
				for (e in cast(lib, IModsAssetLibrary).getFiles(folder))
					if (!content.contains(e)) content.push(e);
			}
			#end
		}
		return content;
	}

	/** 列出某文件夹下的子文件夹。 */
	public function getFolders(folder:String, ?source:Dynamic):Array<String> {
		var content:Array<String> = [];
		for (l in libraries) {
			final lib = getCleanLibrary(l);
			if (lib == null) continue;
			#if MOD_SUPPORT
			if (lib is IModsAssetLibrary) {
				for (e in cast(lib, IModsAssetLibrary).getFolders(folder))
					if (!content.contains(e)) content.push(e);
			}
			#end
		}
		return content;
	}

	/** 某个资源是否存在（官方 API）。 */
	public function existsSpecific(id:String, type:String, ?source:Dynamic):Bool {
		if (!StringTools.startsWith(id, "assets/"))
			return existsSpecific('assets/$id', type, source);
		for (l in libraries) {
			final lib = getCleanLibrary(l);
			if (lib != null && lib.exists(id, type)) return true;
		}
		return false;
	}

	/** 取某个资源（官方 API）。 */
	public function getSpecificAsset(id:String, type:String, ?source:Dynamic):Dynamic {
		if (!StringTools.startsWith(id, "assets/")) {
			final a = getSpecificAsset('assets/$id', type, source);
			if (a != null) return a;
		}
		for (l in libraries) {
			final lib = getCleanLibrary(l);
			if (lib == null) continue;
			final a = lib.getAsset(id, type);
			if (a != null) return a;
		}
		return null;
	}

	/** 取某个资源的真实路径（官方 API）。 */
	public function getSpecificPath(id:String, ?source:Dynamic):Null<String> {
		for (l in libraries) {
			final lib = getCleanLibrary(l);
			if (lib == null) continue;
			final p2 = lib.getPath(id);
			if (p2 != null) return p2;
		}
		return null;
	}

	/** 重置到默认库（官方 API）。 */
	public function reset():Void {
		unloadLibraries();
		libraries.resize(0);
		for (d in __defaultLibraries) addLibrary(d);
	}
}
