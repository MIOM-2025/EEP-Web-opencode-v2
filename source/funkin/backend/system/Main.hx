package funkin.backend.system;

import flixel.addons.transition.FlxTransitionSprite.GraphicTransTileDiamond;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.TransitionData;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.system.ui.FlxSoundTray;
import funkin.backend.assets.AssetsLibraryList;
import funkin.backend.assets.ModsFolder;
import funkin.backend.system.framerate.Framerate;
import funkin.backend.assets.AssetSource;
import funkin.backend.system.framerate.SystemInfo;
import funkin.backend.system.modules.*;
import funkin.editors.SaveWarning;
import openfl.Assets;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.text.TextFormat;
import openfl.utils.AssetLibrary;
import lime.system.System as LimeSystem;

#if (ALLOW_MULTITHREADING && !html5)
#if sys
import sys.thread.Thread;
#end
#end

class Main extends Sprite
{
	static var __cneRenderLogged:Bool = false;
	public static var instance:Main;

	public static var modToLoad:String = "Elmore_Ending_Pain";
	public static var forceGPUOnlyBitmapsOff:Bool = #if (desktop || mobile) false #else true #end;
	public static var noTerminalColor:Bool = false;
	public static var verbose:Bool = false;

	public static var scaleMode:FunkinRatioScaleMode;
	
	public static var framerateSprite:Framerate;

	var gameWidth:Int = 1280;
	var gameHeight:Int = 720;
	var skipSplash:Bool = true;
	var startFullscreen:Bool = false;

	public static var game:FunkinGame;

	/**
	 * The time since the game was focused last time in seconds.
	 */
	public static var timeSinceFocus(get, never):Float;
	public static var time:Int = 0;

	#if (ALLOW_MULTITHREADING && !html5)
	public static var gameThreads:Array<Thread> = [];
	#end

	public static function preInit() {
		funkin.backend.utils.NativeAPI.registerAsDPICompatible();
		#if !html5
		funkin.backend.system.CommandLineHandler.parseCommandLine(Sys.args());
		funkin.backend.system.Main.fixWorkingDirectory();
		#end
	}

	public function new()
	{
		super();

		instance = this;

		#if (mobile && !html5)
		#if android
		StorageUtil.requestPermissions();
		#end
		Sys.setCwd(StorageUtil.getStorageDirectory());
		#end

		CrashHandler.init();

		#if !web framerateSprite = new Framerate(); #end

		addChild(game = new FunkinGame(gameWidth, gameHeight, MainState, Options.framerate, Options.framerate, skipSplash, startFullscreen));

		#if (android && !html5) FlxG.android.preventDefaultKeys = [BACK]; #end

		#if !web
		addChild(framerateSprite);
		#if (mobile && !html5)
		FlxG.stage.window.onResize.add((w:Int, h:Int) -> framerateSprite.setScale());
		#end
		SystemInfo.init();
		#end
		
		#if html5

		// 渲染诊断：确认 flixel 用的是哪种绘制路径（WebGL 下必须是 DRAW_TILES）
		trace('[CNE-RENDER] renderMethod=' + FlxG.renderMethod + ' (0=BLITTING,1=DRAW_TILES)'
			+ ' stage=' + (FlxG.stage != null ? (FlxG.stage.stageWidth + 'x' + FlxG.stage.stageHeight) : 'null')
			+ ' camera=' + (FlxG.camera != null ? (FlxG.camera.width + 'x' + FlxG.camera.height) : 'null')
			+ ' cameras=' + (FlxG.cameras != null && FlxG.cameras.list != null ? FlxG.cameras.list.length : -1)
			+ ' game=' + (FlxG.game != null)
			+ ' state=' + (FlxG.state != null ? Type.getClassName(Type.getClass(FlxG.state)) : 'null'));
		// 定期报告相机状态：画面空白时用来判断「相机到底有没有在渲染」
		var __cneCamTick:Int = 0;
		FlxG.signals.postUpdate.add(function() {
			__cneCamTick++;
			if (__cneCamTick % 120 == 0) {
				var desc:StringBuf = new StringBuf();
				desc.add('[CNE-CAM] 相机数=' + (FlxG.cameras.list != null ? FlxG.cameras.list.length : -1));
				if (FlxG.cameras.list != null) {
					for (i in 0...FlxG.cameras.list.length) {
						var c = FlxG.cameras.list[i];
						desc.add(' | #' + i + ' ' + (c != null ? (c.width + "x" + c.height + " a=" + c.alpha + " v=" + c.visible + " bg=" + c.bgColor + " shaders=" + (c._shaders != null ? c._shaders.length : -1)) : 'null'));
					}
				}
				if (FlxG.state != null) desc.add(' state=' + Type.getClassName(Type.getClass(FlxG.state)));
				trace(desc.toString());
			}
			if (__cneRenderLogged == null) { __cneRenderLogged = true;
				trace('[CNE-RENDER-2] state=' + (FlxG.state != null ? Type.getClassName(Type.getClass(FlxG.state)) : 'null')
					+ ' camView=' + (FlxG.camera != null ? (FlxG.camera.width + 'x' + FlxG.camera.height + ' @' + FlxG.camera.x + ',' + FlxG.camera.y) : 'null')
					+ ' stage=' + (FlxG.stage != null ? (FlxG.stage.stageWidth + 'x' + FlxG.stage.stageHeight) : 'null'));
			}
		});
		// Web 特定初始化
		initWebSystems();
		#end
	}
	
	#if html5
	function initWebSystems():Void
	{
		// 初始化虚拟文件系统
		funkin.backend.utils.VirtualFileSystem.init();
		
		// 设置画布尺寸响应
		FlxG.signals.postUpdate.add(onWebResize);
		
		// 音频上下文解锁（需要用户交互）
		// 注：FlxG.sound.useHTML5Audio 是较新版 flixel 的字段，本项目固定的 cne-flixel commit 没有，
		// 这里用反射设置，有就生效、没有就跳过（web 音频本来就走 lime 的 howler 后端）。
		Reflect.setField(FlxG.sound, "useHTML5Audio", true);
	}
	
	function onWebResize():Void
	{
		#if js
		var canvas:Dynamic = @:privateAccess Lib.current.stage.__canvas;
		if (canvas != null) {
			var rect = canvas.getBoundingClientRect();
			if (scaleMode != null) {
				Reflect.callMethod(scaleMode, Reflect.field(scaleMode, "resetSize"), [rect.width, rect.height]);
			}
		}
		#end
	}
	#end

	@:dox(hide)
	public static var audioDisconnected:Bool = false;

	public static var changeID:Int = 0;
	public static var pathBack = #if (windows || linux)
			"../../../../"
		#elseif mac
			"../../../../../../../"
		#else
			"../../../../"
		#end;
	public static var startedFromSource:Bool = #if TEST_BUILD true #else false #end;


	private static var __threadCycle:Int = 0;
	public static function execAsync(func:Void->Void) {
		#if (ALLOW_MULTITHREADING && !html5)
		var thread = gameThreads[(__threadCycle++) % gameThreads.length];
		thread.events.run(func);
		#else
		func();
		#end
	}

	private static function getTimer():Int {
		return time = Lib.getTimer();
	}

	public static function loadGameSettings() {
		WindowUtils.init();
		SaveWarning.init();
		MemoryUtil.init();
		@:privateAccess
		FlxG.game.getTimer = getTimer;
		#if (ALLOW_MULTITHREADING && !html5)
		for(i in 0...4)
			gameThreads.push(Thread.createWithEventLoop(function() {Thread.current().events.promise();}));
		#end
		FunkinCache.init();
		Paths.assetsTree = new AssetsLibraryList();

		#if (UPDATE_CHECKING && !html5)
		funkin.backend.system.updating.UpdateUtil.init();
		#end
		ShaderResizeFix.init();
		Logs.init();
		Paths.init();

		hscript.Interp.importRedirects = funkin.backend.scripting.Script.getDefaultImportRedirects();

		#if GLOBAL_SCRIPT
		funkin.backend.scripting.GlobalScript.init();
		#end

		var lib = new AssetLibrary();
		@:privateAccess
		lib.__proxy = Paths.assetsTree;
		Assets.registerLibrary('default', lib);

		funkin.options.PlayerSettings.init();
		Options.load();

		FlxG.fixedTimestep = false;

		FlxG.scaleMode = scaleMode = new FunkinRatioScaleMode();

		Conductor.init();
		AudioSwitchFix.init();
		EventManager.init();
		FlxG.signals.focusGained.add(onFocus);
		FlxG.signals.preStateSwitch.add(onStateSwitch);
		FlxG.signals.postStateSwitch.add(onStateSwitchPost);

		FlxG.mouse.useSystemCursor = !Controls.instance.touchC;
		#if (DARK_MODE_WINDOW && !html5)
		if(funkin.backend.utils.NativeAPI.hasVersion("Windows 10")) funkin.backend.utils.NativeAPI.redrawWindowHeader();
		#end

		ModsFolder.init();
		#if (MOD_SUPPORT && !html5)
		if (FileSystem.exists(#if (mobile && !html5) StorageUtil.getStorageDirectory(true) + #end "mods/autoload.txt"))
			modToLoad = File.getContent(#if (mobile && !html5) StorageUtil.getStorageDirectory(true) + #end "mods/autoload.txt").trim();

		ModsFolder.switchMod(modToLoad.getDefault(Options.lastLoadedMod));
		#elseif html5
		// Web: 直接加载默认模组
		ModsFolder.switchMod("Elmore_Ending_Pain");
		#end

		initTransition();
		
		#if (mobile && !html5)
		LimeSystem.allowScreenTimeout = Options.screenTimeOut;
		#end
	}

	public static function refreshAssets() @:privateAccess {
		FunkinCache.instance.clearSecondLayer();

		var game = FlxG.game;
		var daSndTray = Type.createInstance(game._customSoundTray = funkin.menus.ui.FunkinSoundTray, []);
		var index:Int = game.numChildren - 1;

		if(game.soundTray != null)
		{
			var newIndex:Int = game.getChildIndex(game.soundTray);
			if(newIndex != -1) index = newIndex;
			game.removeChild(game.soundTray);
			game.soundTray.__cleanup();
		}

		game.addChildAt(game.soundTray = daSndTray, index);
	}

	public static function initTransition() {
		var diamond:FlxGraphic = FlxGraphic.fromClass(GraphicTransTileDiamond);
		diamond.persist = true;
		diamond.destroyOnNoUse = false;

		FlxTransitionableState.defaultTransIn = new TransitionData(FADE, 0xFF000000, 1, new FlxPoint(0, -1), {asset: diamond, width: 32, height: 32},
			new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4));
		FlxTransitionableState.defaultTransOut = new TransitionData(FADE, 0xFF000000, 0.7, new FlxPoint(0, 1),
			{asset: diamond, width: 32, height: 32}, new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4));
	}

	public static function onFocus() {
		_tickFocused = FlxG.game.ticks;
	}

	private static function onStateSwitch() {
		scaleMode.resetSize();
	}

	private static function onStateSwitchPost() {
		// manual asset clearing since base openfl one does'nt clear lime one
		// does'nt clear bitmaps since flixel fork does it auto

		@:privateAccess {
			// clear uint8 pools
			for(length=>pool in openfl.display3D.utils.UInt8Buff._pools) {
				for(b in pool.clear())
					b.destroy();
			}

			openfl.display3D.utils.UInt8Buff._pools.clear();
		}

		MemoryUtil.clearMajor();
	}

	public static var noCwdFix:Bool = false;
	public static function fixWorkingDirectory() {
		#if (windows && !html5)
		if (!noCwdFix && !sys.FileSystem.exists('manifest/default.json')) {
			Sys.setCwd(haxe.io.Path.directory(Sys.programPath()));
		}
		#elseif (switch && !html5)
		Sys.setCwd(haxe.io.Path.addTrailingSlash(openfl.filesystem.File.applicationStorageDirectory.nativePath));
		#end
	}

	private static var _tickFocused:Float = 0;
	public static function get_timeSinceFocus():Float {
		return (FlxG.game.ticks - _tickFocused) / 1000;
	}
}