package funkin.backend.assets;

import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.backend.system.MainState;
import haxe.io.Path;
import lime.text.Font;
import openfl.text.Font as OpenFLFont;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;

using StringTools;
#if (MOD_SUPPORT && !html5)
#if sys
import sys.FileSystem;
#end
#end

#if (mobile || html5)
import funkin.backend.utils.StorageUtil;
#end


class ModsFolder {
	/**
	 * INTERNAL - Only use when editing source mods!!
	 */
	@:dox(hide) public static var onModSwitch:FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

	/**
	 * Current mod folder. Will affect `Paths`.
	 */
	public static var currentModFolder:String = null;
	/**
	 * Path to the `assets` folder.
	 */
	public static var assetsPath:String = #if (mobile && !html5) StorageUtil.getStorageDirectory(true) + "assets/" #else "assets/" #end;
	/**
	 * Path to the `mods` folder.
	 */
	public static var modsPath:String = #if (mobile && !html5) StorageUtil.getStorageDirectory(true) + "mods/" #else "mods/" #end;
	/**
	 * Path to the `addons` folder.
	 */
	public static var addonsPath:String = #if (mobile && !html5) StorageUtil.getStorageDirectory(true) + "addons/" #else "addons/" #end;

	/**
	 * If accessing a file as assets/data/global/LIB_mymod.hx should redirect to mymod:assets/data/global.hx
	 */
	public static var useLibFile:Bool = true;

	/**
	 * Whenever its the first time mods has been reloaded.
	 */
	public static var firstTime:Bool = true;

	/**
	 * Array of all mod folder names found.
	 */
	public static var availableMods:Array<String> = [];

	/**
	 * Array of all mod folder names found that are from steam workshop.
	 */
	public static var steamMods:Array<String> = [];

	public static function getAssetPath(path:String):String
	{
		var fullPath = assetsPath + path;
		#if (mobile && !html5)
		if (!FileSystem.exists(fullPath))
			return Path.join([sys.FileSystem.fullPath(assetsPath), path]);
		#end
		return fullPath;
	}

	public static function getModPath(path:String):String
	{
		var fullPath = modsPath + path;
		#if (mobile && !html5)
		if (!FileSystem.exists(fullPath))
			return Path.join([sys.FileSystem.fullPath(modsPath), path]);
		#end
		return fullPath;
	}

	public static function getAddonsPath(path:String):String
	{
		var fullPath = addonsPath + path;
		#if (mobile && !html5)
		if (!FileSystem.exists(fullPath))
			return Path.join([sys.FileSystem.fullPath(addonsPath), path]);
		#end
		return fullPath;
	}

	/**
	 * Initializes the mod folder.
	 */
	public static function init()
	{
		#if (mobile && !html5)
		StorageUtil.requestPermissions();
		Sys.setCwd(StorageUtil.getStorageDirectory());
		#end

		availableMods = [];
		steamMods = [];

		#if (MOD_SUPPORT && !html5)
		if (!FileSystem.exists(modsPath))
			FileSystem.createDirectory(modsPath);
		if (!FileSystem.exists(addonsPath))
			FileSystem.createDirectory(addonsPath);
		#end

		loadMods();
	}

	/**
	 * Loads all available mods from the mods folder.
	 */
	public static function loadMods()
	{
		availableMods = [];
		steamMods = [];

		#if (MOD_SUPPORT && !html5)
		if (FileSystem.exists(modsPath))
		{
			for (mod in FileSystem.readDirectory(modsPath))
			{
				if (FileSystem.isDirectory(Path.join([modsPath, mod])))
				{
					availableMods.push(mod);
				}
			}
		}
		#elseif html5
		// web 下没有文件系统，无法列目录。
		// 改从资源清单（页面注入的 window.__CNE_ASSETS）里提取 mods/<名字>/ 的唯一目录名——
		// 这正是构建时扫出来的那份清单，mod 的文件都在里面。
		var list:Dynamic = untyped js.Browser.window.__CNE_ASSETS;
		if (list != null)
		{
			var i:Int = 0;
			while (i < list.length)
			{
				var id:Dynamic = list[i].id;
				i++;
				if (id == null) continue;
				var path:String = StringTools.urlDecode(Std.string(id));
				if (!StringTools.startsWith(path, modsPath)) continue;
				var rest:String = path.substr(modsPath.length);
				var slash:Int = rest.indexOf("/");
				if (slash <= 0) continue;
				var name:String = rest.substr(0, slash);
				if (name != "" && !availableMods.contains(name)) availableMods.push(name);
			}
		}
		trace('[CNE-MODS] web 下从资源清单解析到 ' + availableMods.length + ' 个 mod: ' + availableMods.join(", "));
		#end
	}

	/**
	 * Switches the current mod folder.
	 */
	public static function switchMod(modName:String)
	{
		if (modName == null || modName == "")
		{
			currentModFolder = null;
			onModSwitch.dispatch(null);
			return;
		}

		var fullPath = Path.join([modsPath, modName]);
		#if (MOD_SUPPORT && !html5)
		if (!FileSystem.exists(fullPath))
		{
			trace("Mod folder does not exist: " + fullPath);
			return;
		}
		#elseif html5
		// web 下没有文件系统，用清单里解析出的列表判断
		if (!availableMods.contains(modName))
		{
			trace("[CNE-MODS] 未知 mod（不在资源清单里）: " + modName);
			return;
		}
		#end

		currentModFolder = modName;
		onModSwitch.dispatch(modName);
	}


	/**
	 * 已加载的 mod 库。
	 *
	 * 注意：原版靠 LIB_ 机制维护这个列表，v2 重写 ModsFolder 时把这套逻辑弄丢了，
	 * 但 MusicBeatState / MusicBeatSubstate / GlobalScript / TranslationUtil /
	 * CreditsMain / OptionsMenu 都还在调用，所以在这里补回来。
	 * web 构建下 MOD_SUPPORT 是关闭的，列表为空即可。
	 */
	public static var loadedModLibs:Array<ModsFolderLibrary> = [];

	/** 已登记的字体（原版有 registerFont，v2 重写时丢了，ModsFolderLibrary 仍在调用）。 */
	public static var loadedFonts:Array<Dynamic> = [];

	public static function registerFont<T>(font:T):T {
		if (font != null && !loadedFonts.contains(cast font)) loadedFonts.push(cast font);
		return font;
	}

	/** 可用 mod 列表（web 下由 loadMods 从资源清单解析）。 */
	public static function getModsList():Array<String> {
		return availableMods;
	}

	/**
	 * 为某个 mod（或 addon）建一个资源库并登记。
	 *
	 * 原版靠 LIB_ 机制维护，v2 重写 ModsFolder 时丢了，但 MainState 仍在调用它。
	 * web 上资源库从内存磁盘取数据（见 ModsFolderLibrary 的 html5 分支）。
	 */
	public static function loadModLib(path:String, name:String):ModsFolderLibrary {
		var lib = new ModsFolderLibrary(path, name, name);
		if (!loadedModLibs.contains(lib)) loadedModLibs.push(lib);
		return lib;
	}

	public static function getLoadedMods():Array<String>
	{
		var out:Array<String> = [];
		for (lib in loadedModLibs)
			if (lib.modName != null && !out.contains(lib.modName)) out.push(lib.modName);
		return out;
	}

	public static function getLoadedModsLibs(includeDefault:Bool = false):Array<ModsFolderLibrary>
	{
		return loadedModLibs;
	}

	/**
	 * Gets the current mod folder path.
	 */
	public static function getCurrentModPath():String
	{
		if (currentModFolder == null)
			return null;
		return Path.join([modsPath, currentModFolder]);
	}

	/**
	 * Gets the mod folder path for a specific mod.
	 */
	public static function getModFolderPath(modName:String):String
	{
		return Path.join([modsPath, modName]);
	}
}
