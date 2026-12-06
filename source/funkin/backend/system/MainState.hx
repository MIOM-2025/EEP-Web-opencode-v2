package funkin.backend.system;

#if MOD_SUPPORT
#if sys
import sys.FileSystem;
#end
#end
import flixel.FlxState;
#if (mobile && !html5)
import mobile.funkin.backend.system.CopyState;
#end
import funkin.backend.assets.AssetsLibraryList;
import funkin.backend.assets.ModsFolder;
#if MOD_SUPPORT
import funkin.backend.assets.ModsFolderLibrary;
#end
import funkin.backend.chart.EventsData;
import funkin.backend.system.framerate.Framerate;
#if MOD_SUPPORT
import funkin.editors.ModConfigWarning;
#end
import funkin.menus.TitleState;
import funkin.backend.scripting.ModState;
import haxe.io.Path;

@dox(hide)
typedef AddonInfo = {
	var name:String;
	var path:String;
}

/**
 * Simple state used for loading the game
 */
class MainState extends FlxState {
	public static var initiated:Bool = false;
	public override function create() {
		super.create();
		#if (mobile || web)
		if (funkin.backend.system.Main.framerateSprite != null)
			funkin.backend.system.Main.framerateSprite.setScale();
		#end
		if (!initiated)
		{
			Main.loadGameSettings();
			#if (mobile && !html5)
			if (!CopyState.checkExistingFiles())
			{
				FlxG.switchState(new CopyState());
				return;
			}
			#end
		}
		else
		{
			#if TOUCH_CONTROLS
			mobile.funkin.backend.utils.MobileData.clearTouchPadData();
			#end
		}

		trace('[CNE-MAIN] 到达 initiated 之前');
		initiated = true;

		#if TOUCH_CONTROLS
		mobile.funkin.backend.utils.MobileData.init();
		#end

		#if (sys && !html5)
		CoolUtil.deleteFolder('.temp/'); // delete temp folder
		#end
		trace('[CNE-MAIN] 到达 Options.save 之前');
		Options.save();

		trace('[CNE-MAIN] 到达 resetCustomControls 之前');
		ControlsUtil.resetCustomControls();
		trace('[CNE-MAIN] 到达 bitmap.reset 之前');
		FlxG.bitmap.reset();
		trace('[CNE-MAIN] 到达 sound.destroy 之前');
		FlxG.sound.destroy(true);

		trace('[CNE-MAIN] 到达 assetsTree.reset 之前');
		Paths.assetsTree.reset();

		#if MOD_SUPPORT
		#if !html5
		inline function isDirectory(path:String):Bool
			return FileSystem.exists(path) && FileSystem.isDirectory(path);
		#end

		inline function ltrim(str:String, prefix:String):String
			return str.substr(prefix.length).ltrim();

		inline function loadLib(path:String, name:String)
			Paths.assetsTree.addLibrary(ModsFolder.loadModLib(path, name));

		#if !html5
		var _lowPriorityAddons:Array<AddonInfo> = [];
		var _highPriorityAddons:Array<AddonInfo> = [];
		var _noPriorityAddons:Array<AddonInfo> = [];

		var addonPaths = [
			ModsFolder.addonsPath,
			(
				ModsFolder.currentModFolder != null ?
					ModsFolder.modsPath + ModsFolder.currentModFolder + "/addons/" :
					null
			)
		];

		for(path in addonPaths) {
			if (path == null) continue;
			if (!isDirectory(path)) continue;

			for(addon in FileSystem.readDirectory(path)) {
				if(!FileSystem.isDirectory(path + addon)) {
					switch(Path.extension(addon).toLowerCase()) {
						case 'zip':
							addon = Path.withoutExtension(addon);
						default:
							continue;
					}
				}

				var data:AddonInfo = {
					name: addon,
					path: path + addon
				};

				if (addon.startsWith("[LOW]")) _lowPriorityAddons.insert(0, data);
				else if (addon.startsWith("[HIGH]")) _highPriorityAddons.insert(0, data);
				else _noPriorityAddons.insert(0, data);
			}
		}

		for (addon in _lowPriorityAddons)
			loadLib(addon.path, ltrim(addon.name, "[LOW]"));
		#end

		if (ModsFolder.currentModFolder != null)
			loadLib(ModsFolder.modsPath + ModsFolder.currentModFolder, ModsFolder.currentModFolder);

		#if !html5
		for (addon in _noPriorityAddons)
			loadLib(addon.path, addon.name);

		for (addon in _highPriorityAddons)
			loadLib(addon.path, ltrim(addon.name, "[HIGH]"));
		#end
		#end

		Flags.reset();
		Flags.load();
		funkin.savedata.FunkinSave.init();

		TranslationUtil.findAllLanguages();
		TranslationUtil.setLanguage(Flags.DISABLE_LANGUAGES ? Flags.DEFAULT_LANGUAGE : null);
		ModsFolder.onModSwitch.dispatch(ModsFolder.currentModFolder); // Loads global.hx
		MusicBeatTransition.script = Flags.DEFAULT_TRANSITION_SCRIPT;
		WindowUtils.resetAffixes(false);
		WindowUtils.setWindow();
		Main.refreshAssets();
		DiscordUtil.init();
		EventsData.reloadEvents();
		ControlsUtil.loadCustomControls();
		TitleState.initialized = false;

		if (Framerate.isLoaded)
			Framerate.instance.reload();

		#if (sys && !html5)
		CoolUtil.safeAddAttributes('.temp/', NativeAPI.FileAttribute.HIDDEN);
		#end

		FlxG.game.soundTray.reloadText(true);

		// 警告界面里勾了“不再显示”就把开关写进存档，这里读存档，而不是只看编译开关
		var hideWarningScreen:Bool = FlxG.save.data != null && FlxG.save.data.hideWarning == true;
		if (Flags.DISABLE_WARNING_SCREEN || hideWarningScreen)
		{
			// 跳过警告时直接进模组主菜单，别落到引擎原始主菜单
			trace('[CNE-MAIN] 跳过警告页 -> ModState(MainMenu)');
			FlxG.switchState(new ModState("MainMenu"));
			return;
		}
		var startState:Class<FlxState> = funkin.menus.WarningState;

		#if MOD_SUPPORT
		if (Options.devMode && Options.allowConfigWarning) {
			var lib:ModsFolderLibrary;
			for (e in Paths.assetsTree.libraries) if ((lib = cast AssetsLibraryList.getCleanLibrary(e)) is ModsFolderLibrary
				&& lib.modName == ModsFolder.currentModFolder)
			{
				if (lib.exists(Paths.ini("config/modpack"), lime.utils.AssetType.TEXT)) break;

				FlxG.switchState(new ModConfigWarning(lib, startState));
				return;
			}
		}
		#end

		trace('[CNE-MAIN] 准备 switchState -> ' + Type.getClassName(startState));
		FlxG.switchState(cast Type.createInstance(startState, []));
	}
}
