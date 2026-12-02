package funkin.backend.assets;

import flixel.util.FlxSignal.FlxTypedSignal;
import flixel.util.typeLimit.OneOfTwo;
import haxe.io.Path;
import haxe.ds.StringMap;
import openfl.display.BitmapData;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;

#if (MOD_SUPPORT && !html5)
import sys.FileSystem;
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

	public var onChange(get, never):FlxTypedSignal<String->Void>;
	public function get_onChange():FlxTypedSignal<String->Void> {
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
		onChange.dispatch(library.name);
	}

	/**
	 * Removes a library from the list.
	 */
	public function removeLibrary(library:AssetLibrary)
	{
		libraries.remove(library);
		onChange.dispatch(library.name);
	}

	/**
	 * Loads all default libraries.
	 */
	public static function loadDefaultLibraries()
	{
		if (!USE_ADAPTED_ASSETS)
		{
			__defaultLibraries.push(new AssetsLibraryList());
			__defaultLibraries[0].name = 'default';
			__defaultLibraries[0].loadManifest(AssetManifest.fromAssets("assets/"));
		}
		else
		{
			__defaultLibraries.push(new AssetsLibraryList());
			__defaultLibraries[0].name = 'default';
			
			// Load adapted assets
			#if html5
			__defaultLibraries[0].loadManifest(AssetManifest.fromAssets("assets/"));
			#elseif cpp
			__defaultLibraries[0].loadManifest(AssetManifest.fromAssets("assets/"));
			#elseif neko
			__defaultLibraries[0].loadManifest(AssetManifest.fromAssets("assets/"));
			#elseif hl
			__defaultLibraries[0].loadManifest(AssetManifest.fromAssets("assets/"));
			#end
			
			// assets folder
			__defaultLibraries.push(ModsFolder.loadLibraryFromFolder('assets', #if (mobile || web) "" #else StorageUtil.getStorageDirectory(true) + "assets/" #end, true, SOURCE));
			
			// data folder
			__defaultLibraries.push(ModsFolder.loadLibraryFromFolder('data', #if (mobile || web) "" #else StorageUtil.getStorageDirectory(true) + "data/" #end, true, SOURCE));
			
			// mods folder
			__defaultLibraries.push(ModsFolder.loadLibraryFromFolder('mods', #if (mobile || web) "" #else StorageUtil.getStorageDirectory(true) + "mods/" #end, true, SOURCE));
			
			// addons folder
			__defaultLibraries.push(ModsFolder.loadLibraryFromFolder('addons', #if (mobile || web) "" #else StorageUtil.getStorageDirectory(true) + "addons/" #end, true, SOURCE));
		}
		for (d in __defaultLibraries) addLibrary(d);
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
		if (library.name == null) library.name = "default";
		library.onChange.add(onLibraryChange);
		addLibrary(library);
	}
	
	function onLibraryChange(name:String) {
		onChange.dispatch(name);
	}

	/**
	 * Returns a list of all loaded libraries.
	 */
	public function getLibraries():Array<AssetLibrary>
		return libraries;
}

class ModsFolderLibrary extends AssetsLibraryList {
	
	public var modName:String;
	
	public function new(modName:String) {
		super();
		this.modName = modName;
	}
	
	@:keep public function loadModLibrary(library:AssetLibrary) {
		if (library.name == null) library.name = modName + ":" + library.name;
		super.loadModLibrary(library);
	}
}
