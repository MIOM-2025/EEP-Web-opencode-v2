package funkin.editors.character;

// [web-exclude] 类型里用到被 web 排除的 flxanimate 符号类型；整个文件在 web 下排除。
#if !web

import flixel.text.FlxText.FlxTextFormat;
import flixel.text.FlxText.FlxTextFormatMarkerPair;
#if !web
import flxanimate.animate.FlxAnim.FlxSymbolAnimation;
import flxanimate.animate.FlxSymbol;
import flxanimate.animate.FlxElement;
import flxanimate.animate.SymbolParameters;
import flxanimate.animate.FlxKeyFrame;
import flxanimate.animate.FlxTimeline;
#end
import flixel.graphics.frames.FlxFrame;
import flixel.animation.FlxAnimation;
import openfl.geom.Rectangle;
import funkin.backend.utils.XMLUtil.AnimData;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;

using StringTools;

class CharacterAnimButton extends UIButton {

	var anim:OneOfTwo<FlxAnimation, FlxSymbolAnimation>;

	public function new(X:Float=0, Y:Float=0, Label:String="", OnClick:Void->Void, ?anim:OneOfTwo<FlxAnimation, FlxSymbolAnimation>)
	{
		super(X, Y, Label, OnClick);
		this.anim = anim;
	}

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		if (anim != null)
		{
			#if !web
			if (anim._1 != null)
			{
				var tmpAnim = anim._1;
				graphic = tmpAnim.symbol.getGraphic(tmpAnim.currentFrame);
			}
			else if (anim._0 != null)
			{
				var tmpAnim = anim._0;
				graphic = tmpAnim.frames[tmpAnim.curFrame];
			}
			#end
		}
	}
}
#end
