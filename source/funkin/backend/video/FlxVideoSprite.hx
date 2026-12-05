package funkin.backend.video;

import flixel.FlxSprite;
import flixel.FlxG;
import flixel.util.FlxDestroyUtil;
import openfl.Assets;
import openfl.display.BitmapData;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.media.Sound;
import openfl.media.SoundChannel;
import openfl.media.SoundTransform;
#if html5
// 原来 import 的 js.html.HTMLVideoElement / HTMLCanvasElement / CanvasRenderingContext2D
// 在 Haxe 里不存在（正确的是 js.html.VideoElement / CanvasElement），
// 而且这些字段本来就声明为 Dynamic、根本没用到这些类型，所以直接删掉。
import js.Browser;
#end

/**
 * Web 兼容的 FlxVideoSprite 实现
 * 使用 HTML5 原生 <video> 元素 + Canvas 渲染，替代 hxvlc
 */
class FlxVideoSprite extends FlxSprite
{
	// 原写法 "public var x(null):Dynamic" 不是合法 Haxe property 语法，编译直接报 Unexpected )。
	// 这里就是普通字段，代码里直接赋值。
	public var videoElement:Dynamic;
	public var canvas:Dynamic;
	public var context:Dynamic;
	
	var _playing:Bool = false;
	var _paused:Bool = true;
	var _volume:Float = 1.0;
	var _looped:Bool = false;
	var _onFormatSetup:Dynamic->Void = null;
	var _onEndReached:Dynamic->Void = null;
	var _onError:Dynamic->Void = null;
	var _videoPath:String = "";
	var _autoPlay:Bool = false;
	var _formatSetupFired:Bool = false;

	public function new(x:Float = 0, y:Float = 0)
	{
		super(x, y);
		
		#if html5
		initHTMLElement();
		#end
	}

	#if html5
	function initHTMLElement():Void
	{
		videoElement = Browser.document.createElement("video");
		videoElement.style.display = "none";
		videoElement.crossOrigin = "anonymous";
		videoElement.playsInline = true;
		videoElement.preload = "metadata";
		
		canvas = Browser.document.createElement("canvas");
		context = canvas.getContext("2d", { alpha: true, desynchronized: true });
		
		videoElement.addEventListener("loadedmetadata", onLoadedMetadata);
		videoElement.addEventListener("ended", onEnded);
		videoElement.addEventListener("error", onVideoError);
		videoElement.addEventListener("canplay", onCanPlay);
		videoElement.addEventListener("playing", onPlaying);
		videoElement.addEventListener("pause", onPause);
		videoElement.addEventListener("timeupdate", onTimeUpdate);
		
		Browser.document.body.appendChild(videoElement);
	}

	function onLoadedMetadata(_):Void
	{
		if (!_formatSetupFired && _onFormatSetup != null) {
			_formatSetupFired = true;
			canvas.width = videoElement.videoWidth;
			canvas.height = videoElement.videoHeight;
			_onFormatSetup();
		}
	}

	function onCanPlay(_):Void
	{
		if (_autoPlay) {
			play();
		}
	}

	function onEnded(_):Void
	{
		if (_looped) {
			videoElement.currentTime = 0;
			videoElement.play();
		} else if (_onEndReached != null) {
			_onEndReached();
		}
	}

	// 改名为 onVideoError：下面的 onError 是给外部用的回调属性，两者不能同名
	function onVideoError(e):Void
	{
		trace("Video error: " + e);
		if (_onError != null) _onError(e);
	}

	function onPlaying(_):Void
	{
		_playing = true;
		_paused = false;
	}

	function onPause(_):Void
	{
		_playing = false;
		_paused = true;
	}

	function onTimeUpdate(_):Void
	{
		// 可用于同步
	}
	#end

	public function load(path:String, options:Array<String> = []):Void
	{
		_videoPath = path;
		_formatSetupFired = false;
		
		// 解析选项
		for (opt in options) {
			if (opt.startsWith(":input-repeat=")) {
				var repeatCount = Std.parseInt(opt.split("=")[1]);
				_looped = (repeatCount > 1);
			}
		}
		
		#if html5
		// 设置视频源
		var fullPath = Assets.getPath("assets/" + path);
		videoElement.src = fullPath;
		videoElement.load();
		#end
	}

	public function play():Void
	{
		#if html5
		var promise = videoElement.play();
		if (promise != null) {
			promise.catchError(function(e) {
				trace("Video play failed (need user interaction): " + e);
				// 需要用户交互解锁音频
				FlxG.signals.postUpdate.addOnce(unlockAudio);
			});
		}
		_autoPlay = true;
		#end
	}

	function unlockAudio():Void
	{
		#if html5
		if (videoElement != null && _autoPlay) {
			videoElement.play().catchError(function(_) {});
		}
		#end
	}

	public function pause():Void
	{
		#if html5
		if (videoElement != null) {
			videoElement.pause();
		}
		#end
	}

	public function stop():Void
	{
		#if html5
		if (videoElement != null) {
			videoElement.pause();
			videoElement.currentTime = 0;
		}
		#end
	}

	public function destroy():Void
	{
		#if html5
		if (videoElement != null) {
			videoElement.pause();
			videoElement.removeEventListener("loadedmetadata", onLoadedMetadata);
			videoElement.removeEventListener("ended", onEnded);
			videoElement.removeEventListener("error", onVideoError);
			videoElement.removeEventListener("canplay", onCanPlay);
			videoElement.removeEventListener("playing", onPlaying);
			videoElement.removeEventListener("pause", onPause);
			videoElement.removeEventListener("timeupdate", onTimeUpdate);
			
			if (videoElement.parentNode != null) {
				videoElement.parentNode.removeChild(videoElement);
			}
			videoElement = null;
			canvas = null;
			context = null;
		}
		#end
		super.destroy();
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		
		#if html5
		// 将视频帧绘制到 canvas，再作为纹理
		if (videoElement != null && videoElement.readyState >= 3 && !_paused && frames != null && frames.bitmapData != null) {
			try {
				context.drawImage(videoElement, 0, 0, canvas.width, canvas.height);
				frames.bitmapData.draw(canvas, null, null, null, null, true);
			} catch (e:Dynamic) {
				// 忽略绘制错误
			}
		}
		#end
	}

	public function setGraphicSize(width:Int, height:Int):Void
	{
		super.setGraphicSize(width, height);
		#if html5
		if (canvas != null) {
			canvas.width = width;
			canvas.height = height;
		}
		#end
	}

	public var bitmap(get, never):Dynamic;

	function get_bitmap():Dynamic
	{
		return videoElement;
	}

	public var volume(get, set):Float;

	inline function get_volume():Float
	{
		return _volume;
	}

	inline function set_volume(v:Float):Float
	{
		_volume = v;
		#if html5
		if (videoElement != null) {
			videoElement.volume = v;
		}
		#end
		return v;
	}

	public var onFormatSetup(get, set):Dynamic->Void;

	function get_onFormatSetup():Dynamic->Void
	{
		#if html5
		return _onFormatSetup;
		#else
		return null;
		#end
	}

	function set_onFormatSetup(handler:Dynamic->Void):Dynamic->Void
	{
		_onFormatSetup = handler;
		return handler;
	}

	public var onEndReached(get, set):Dynamic->Void;

	function get_onEndReached():Dynamic->Void
	{
		#if html5
		return _onEndReached;
		#else
		return null;
		#end
	}

	function set_onEndReached(handler:Dynamic->Void):Dynamic->Void
	{
		_onEndReached = handler;
		return handler;
	}

	public var onError(get, set):Dynamic->Void;

	function get_onError():Dynamic->Void
	{
		#if html5
		return _onError;
		#else
		return null;
		#end
	}

	function set_onError(handler:Dynamic->Void):Dynamic->Void
	{
		_onError = handler;
		return handler;
	}
}