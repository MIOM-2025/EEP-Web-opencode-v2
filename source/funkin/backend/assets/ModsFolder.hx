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
import sys.FileSystem;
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
