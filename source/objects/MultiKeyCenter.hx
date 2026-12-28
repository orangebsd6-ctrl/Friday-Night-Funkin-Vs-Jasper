package objects;

import openfl.display.BitmapData;
import openfl.display.Shape;
import flixel.graphics.FlxGraphic;

/** A shared, generated center note, so ordinary four-arrow skins work in odd-key charts. */
class MultiKeyCenter
{
	public static function load(sprite:FlxSprite):Void
	{
		var key = 'jasper-center-note';
		var graphic = FlxG.bitmap.get(key);
		if(graphic == null)
		{
			var bitmap = new BitmapData(160*4,160,true,0);
			var shape = new Shape();
			for(i in 0...4)
			{
				var g = shape.graphics;
				g.lineStyle(9,i==0?0x000000:0x0000FF); g.beginFill(i==0?0x879FA7:0xFF0000);
				g.drawCircle(i*160+80,80,i==3?67:60); g.endFill();
				g.lineStyle(4,i==0?0xFFFFFF:0x00FF00); g.drawCircle(i*160+80,80,48);
			}
			bitmap.draw(shape);
			graphic = FlxG.bitmap.add(bitmap,false,key);
		}
		sprite.loadGraphic(graphic,true,160,160);
	}
}
