package funkin.options.categories;

import flixel.input.keyboard.FlxKey;
import lime.system.System as LimeSystem;
#if TOUCH_CONTROLS
import mobile.funkin.backend.system.MobileControlSelectSubState;
#end
#if sys
import sys.io.File;
#end

class MobileOptions extends TreeMenuScreen
{
	#if android
	final lastStorageType:String = Options.storageType;
	var externalPaths:Array<String> = StorageUtil.checkExternalPaths(true);
	var typeNames:Array<String> = ['Data', 'Obb', 'Media', 'External'];
	var typeVars:Array<String> = ['EXTERNAL_DATA', 'EXTERNAL_OBB', 'EXTERNAL_MEDIA', 'EXTERNAL'];
	#end

	public function new()
	{
        #if android
		if (!externalPaths.contains('\n'))
		{
			typeNames = typeNames.concat(externalPaths);
			typeVars = typeVars.concat(externalPaths);
		}
		#end
        
        super('optionsTree.mobile-name', 'optionsTree.mobile-name', 'MobileOptions.');

		#if TOUCH_CONTROLS
		//add(new ArrayOption(getNameID('extraHints'), getDescID('extraHints'), ['NONE', 'SINGLE', 'DOUBLE'], ["None", "Single", "Double"], 'extraHints'));
		add(new Checkbox(getNameID('oldPadTexture'), getDescID('oldPadTexture'), "oldPadTexture", () ->
		{
			MusicBeatState.getState().removeTouchPad();
			MusicBeatState.getState().addTouchPad("LEFT_FULL", "A_B");
		}));
		add(new NumOption(getNameID('touchPadAlpha'), getDescID('touchPadAlpha'), 0, 100, 5, "touchPadAlpha", (alpha:Float) ->
		{
			//MusicBeatState.getState().touchPad.alpha = (alpha / 100);
			if (funkin.backend.system.Controls.instance.touchC)
			{
				FlxG.sound.volumeUpKeys = [];
				FlxG.sound.volumeDownKeys = [];
				FlxG.sound.muteKeys = [];
			}
			else
			{
				FlxG.sound.volumeUpKeys = [FlxKey.PLUS, FlxKey.NUMPADPLUS];
				FlxG.sound.volumeDownKeys = [FlxKey.MINUS, FlxKey.NUMPADMINUS];
				FlxG.sound.muteKeys = [FlxKey.ZERO, FlxKey.NUMPADZERO];
			}
		}));
		// Hitbox 相关选项集中放在一起，方便管理
		add(new ArrayOption(getNameID('hitboxType'), getDescID('hitboxType'), ['noGradient', 'noGradientOld', 'gradient', 'white', 'hidden'],
			["No Gradient", "No Gradient (Old)", "Gradient", "White", "Hidden"], 'hitboxType'));
		add(new ArrayOption("Hitbox Size", "Stretch the hitbox zones: full screen, 16:9 or the game window.", ['fullscreen', 'ratio16x9', 'window'],
			["Full", "16:9", "Window"], 'hitboxSize'));
		add(new NumOption("Hitbox Opacity Idle", "How transparent the hitbox is when you are NOT pressing it.", 0, 100, 5, "hitboxAlphaIdle"));
		add(new NumOption("Hitbox Opacity Press", "How transparent the hitbox is WHILE you press it.", 0, 100, 5, "hitboxAlphaPressed"));
		add(new Checkbox(getNameID('hitboxPos'), getDescID('hitboxPos'), "hitboxPos"));
		#end
		#if (mobile || web)
		add(new Checkbox(getNameID('screenTimeOut'), getDescID('screenTimeOut'), "screenTimeOut", () ->
		{
			LimeSystem.allowScreenTimeout = Options.screenTimeOut;
		}));
		#end
		#if android
		/*add(new ArrayOption(
			"Storage Type",
			"Choose which folder Codename Engine should use! (CHANGING THIS MAKES DELETE YOUR OLD FOLDER!!)",
			typeVars,
			typeNames,
			'storageType'));*/
		#end
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		var pad = MusicBeatState.getState().touchPad;
		if (pad != null) pad.alpha = (Options.touchPadAlpha / 100);
    }
	
	override function close()
	{
		super.close();

		#if android
		if (lastStorageType != Options.storageType) {
			Options.save();
			onStorageChange();
			funkin.backend.utils.NativeAPI.showMessageBox('Notice!', 'Storage Type has been changed and you needed restart the game!!\nPress OK to close the game.');
			LimeSystem.exit(0);
		}
		#end
	}
	
	#if android
	function onStorageChange():Void
	{
		File.saveContent(LimeSystem.applicationStorageDirectory + 'storagetype.txt', Options.storageType);
	
		var lastStoragePath:String = StorageType.fromStrForce(lastStorageType) + '/';
	
		try
		{
			if (Options.storageType != "EXTERNAL")
				Sys.command('rm', ['-rf', lastStoragePath]);
		}
		catch (e:haxe.Exception)
			trace('Failed to remove last directory. (${e.message})');
	}
	#end
}
