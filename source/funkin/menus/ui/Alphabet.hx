package funkin.menus.ui;

import flixel.util.typeLimit.OneOfTwo;
import haxe.ds.Vector;
import funkin.menus.ui.effects.RegionEffect;

import flixel.animation.FlxAnimation;
import flixel.util.FlxDirectionFlags;
import flixel.math.FlxPoint;
import flixel.math.FlxAngle;

import haxe.xml.Access;
using StringTools;
using flixel.util.FlxColorTransformUtil;

// Local type definitions for web build (from flixel.FlxTypes)
@:forward abstract ByteUInt(Int) from Int to Int {
	public inline function new(v:Int) this = v;
}
@:forward abstract UIntUInt(Int) from Int to Int {
	public inline function new(v:Int) this = v;
}
@:forward abstract ShortUInt(Int) from Int to Int {
	public inline function new(v:Int) this = v;
}
@:forward abstract UShortUInt(Int) from Int to Int {
	public inline function new(v:Int) this = v;
}
@:forward abstract ByteInt(Int) from Int to Int {
	public inline function new(v:Int) this = v;
}

@:structInit
final class AlphabetOutline {
	public var anim:String;
	public var x:Float;
	public var y:Float;
}
@:structInit
final class AlphabetComponent {
	@:optional public var refIndex:Null<Int>;
	@:optional public var outIndex:Null<Int>;
	public var anim:String;
	public var x:Float;
	public var y:Float;

	// Precalculated values for angle
	public var shouldRotate:Bool;
	public var angle:Float;
	public var sin:Float;
	public var cos:Float;
	public var scaleX:Float;
	public var scaleY:Float;
	
	public var flipX:Bool;
	public var flipY:Bool;

	public var hasColorMode:Bool;
	public var colorMode:ColorMode;
}

@:structInit
final class AlphabetLetterData {
	@:optional public var isDefault:Bool = false;
	public var advance:Float;
	public var advanceEmpty:Bool;
	public var components:Array<AlphabetComponent>;
	public var startIndex:Int = 0;
}

enum abstract AlphabetAlignment(ByteUInt) from ByteUInt to ByteUInt {
	var LEFT;
	var CENTER;
	var RIGHT;

	public function getMultiplier():Float {
		return switch(this) {
			case CENTER: 0.5;
			case RIGHT: 1.0;
			default: 0.0;
		}
	}
}

enum abstract CaseMode(ByteUInt) from ByteUInt to ByteUInt {
	var UPPER;
	var LOWER;
}

enum abstract AlphabetRenderMode(ByteUInt) from ByteUInt to ByteUInt {
	var NORMAL;
	var OUTLINE;
}

enum abstract ColorMode(ByteInt) from ByteInt to ByteInt {
	var NONE;
	var SINGLE;
	var GRADIENT;
}

class Alphabet {
	public var name:String;
	public var letters:Map<String, AlphabetLetterData>;
	public var spaceWidth:Float;
	public var lineHeight:Float;
	public var baseline:Float;
	public var alignment:AlphabetAlignment;
	public var caseMode:CaseMode;
	public var renderMode:AlphabetRenderMode;
	public var colorMode:ColorMode;
	public var color1:Int;
	public var color2:Int;
	public var outlineColor:Int;
	public var outlineWidth:Float;

	public function new(name:String, letters:Map<String, AlphabetLetterData>, spaceWidth:Float, lineHeight:Float, baseline:Float, alignment:AlphabetAlignment, caseMode:CaseMode, renderMode:AlphabetRenderMode, colorMode:ColorMode, color1:Int, color2:Int, outlineColor:Int, outlineWidth:Float) {
		this.name = name;
		this.letters = letters;
		this.spaceWidth = spaceWidth;
		this.lineHeight = lineHeight;
		this.baseline = baseline;
		this.alignment = alignment;
		this.caseMode = caseMode;
		this.renderMode = renderMode;
		this.colorMode = colorMode;
		this.color1 = color1;
		this.color2 = color2;
		this.outlineColor = outlineColor;
		this.outlineWidth = outlineWidth;
	}

	public function getLetter(char:String):AlphabetLetterData {
		if (letters.exists(char))
			return letters[char];
		if (caseMode == CaseMode.UPPER && letters.exists(char.toLowerCase()))
			return letters[char.toLowerCase()];
		if (caseMode == CaseMode.LOWER && letters.exists(char.toUpperCase()))
			return letters[char.toUpperCase()];
		return null;
	}
}
