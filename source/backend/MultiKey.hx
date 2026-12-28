package backend;

import flixel.input.keyboard.FlxKey;
import flixel.util.FlxColor;

/** Chart lane counts are per side. Legacy mania values follow VS Shaggy. */
class MultiKey
{
	public static inline var MAX_KEYS:Int = 24;
	static final directions:Map<Int,Array<Int>> = [
		1=>[4],2=>[0,3],3=>[0,4,3],5=>[0,1,4,2,3],6=>[0,2,3,0,1,3],
		7=>[0,2,3,4,0,1,3],8=>[0,1,2,3,0,1,2,3],9=>[0,1,2,3,4,0,1,2,3]];
	static final colorOrder:Map<Int,Array<Int>> = [6=>[0,2,3,5,1,8],7=>[0,2,3,4,5,1,8]];
	static final extraColors:Array<FlxColor> = [0xFFFFFFFF,0xFFFFB13D,0xFFFF79BB,0xFF9E68FF,0xFFFFFF54];
	static final extraPalettes:Array<Array<FlxColor>> = [for(color in extraColors) [color,0xFFFFFFFF,0xFF101020]];
	public static function count(song:Dynamic):Int
	{
		if(song == null) return 4;
		var value:Dynamic = Reflect.field(song, 'keyCount');
		if(value == null) value = Reflect.field(song, 'keyAmount');
		if(value == null)
		{
			var mania:Dynamic = Reflect.field(song, 'mania');
			if(mania == null) return 4;
			var number = wholeNumber(mania);
			var index:Null<Int> = Math.isNaN(number) || number < 0 || number > 3 ? null : Std.int(number);
			if(index == null || index < 0 || index > 3) throw 'Unsupported Shaggy mania: $mania. Use keyCount (1-$MAX_KEYS).';
			return [4, 6, 7, 9][index];
		}
		var number = wholeNumber(value);
		if(!Math.isFinite(number) || number != Math.floor(number) || number < 1 || number > MAX_KEYS)
			throw 'Keys per side must be a whole number from 1 to $MAX_KEYS (got $value).';
		return Std.int(number);
	}
	static final numericText = ~/^[+-]?[0-9]+(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?$/;
	static function wholeNumber(value:Dynamic):Float
	{
		var number:Float;
		if(Std.isOfType(value, Int) || Std.isOfType(value, Float)) number = cast value;
		else if(Std.isOfType(value, String))
		{
			var text = StringTools.trim(cast value);
			if(!numericText.match(text)) return Math.NaN;
			number = Std.parseFloat(text);
		}
		else return Math.NaN;
		return Math.isFinite(number) && number == Math.floor(number) ? number : Math.NaN;
	}
	public static function scale(count:Int):Float return Math.min(1, 4 / count);
	public static function direction(lane:Int, count:Int):Int
	{
		var map = directions.get(count);
		return lane < 0 ? 0 : map != null ? map[lane % count] : lane % 4;
	}
	public static function singDirection(lane:Int, count:Int):Int
	{
		var dir = direction(lane, count); return dir == 4 ? 2 : dir;
	}
	public static function colorIndex(lane:Int,count:Int):Int
	{
		if(lane<0)return 0;
		var map=colorOrder.get(count);
		return map!=null?map[lane%count]:count==9?lane%9:direction(lane,count)==4?4:count<=5||lane<4?direction(lane,count):5+lane%4;
	}
	public static function colors(lane:Int, count:Int, pixel:Bool):Array<FlxColor>
	{
		var index=colorIndex(lane,count);
		if(index < 4) return (pixel ? ClientPrefs.data.arrowRGBPixel : ClientPrefs.data.arrowRGB)[index];
		return extraPalettes[index-4];
	}
	public static function glyph(lane:Int,count:Int):String return 'ABCDEFGHI'.charAt(colorIndex(lane,count));
	public static function shaggyAtlas(frames:flixel.graphics.frames.FlxFramesCollection):Bool
		return frames!=null && (frames.exists('A0000') || frames.exists('A0'));
	public static function defaultSkin(normal:String):String
		return PlayState.SONG!=null && PlayState.SONG.mania!=null && Mods.currentModDirectory!='' &&
			VSliceMods.resolve(Mods.currentModDirectory,'images/NOTE_assets.png')!=null?'NOTE_assets':normal;
	public static function actions(count:Int):Array<String>
		return count == 4 ? ['note_left','note_down','note_up','note_right'] : [for(i in 0...count) 'note_${count}k_$i'];
	public static function defaults(count:Int):Array<Array<FlxKey>>
	{
		var keys:Array<FlxKey> = switch(count) {
			case 1: [SPACE]; case 2: [F,J]; case 3: [F,SPACE,J]; case 4: [A,S,W,D];
			case 5: [D,F,SPACE,J,K]; case 6: [S,D,F,J,K,L]; case 7: [S,D,F,SPACE,J,K,L];
			case 8: [A,S,D,F,H,J,K,L]; case 9: [A,S,D,F,SPACE,H,J,K,L];
			default: [Q,W,E,T,A,S,D,F,G,Z,X,C,Y,U,I,O,P,H,J,K,L,V,B,N].slice(0,count);
		};
		var result:Array<Array<FlxKey>> = [for(key in keys) [key,NONE]];
		if(count == 6 || count == 7) {
			result[count-3][1] = LEFT; result[count-2][1] = DOWN; result[count-1][1] = RIGHT;
		}
		return result;
	}
	public static function registerDefaults():Void
	{
		for(count in 1...MAX_KEYS+1) if(count != 4)
		{
			var names = actions(count), binds = defaults(count);
			for(i in 0...count) if(!ClientPrefs.keyBinds.exists(names[i])) ClientPrefs.keyBinds.set(names[i], binds[i]);
		}
	}
	/** Keep side ownership and relative lane position when editing the key count. */
	public static function remap(data:Int, oldCount:Int, newCount:Int):Int
	{
		if(data < 0) return data;
		var lane = data % oldCount;
		var mapped = oldCount == 1 ? Std.int((newCount-1)/2) : Math.round(lane * (newCount-1) / (oldCount-1));
		return mapped + (data >= oldCount ? newCount : 0);
	}
}
