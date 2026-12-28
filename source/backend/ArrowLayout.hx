package backend;

/** Desktop four-key layouts, in the centered HUD's coordinates. */
class ArrowLayout
{
	// Reference implementations:
	// FunkinCrew/Funkin: util/Constants.hx, play/notes/Strumline.hx (atlas padding removed).
	// KadeDev/Kade-Engine: stable/source/PlayState.hx, generateStaticArrows.
	// CodenameCrew/CodenameEngine: game/StrumLine.hx, calculateStartingXPos.
	public static final styles:Array<String> = ['Jasper', 'Psych', 'V-Slice', 'Kade', 'Codename', 'H-Slice+JS', 'JS Engine'];
	// These engines share the original 160 * 0.7 lane pitch and sprite scale.
	public static inline var spacing:Float = 112;
	public static inline var noteScale:Float = 0.7;

	public static function normalize(style:String):String
	{
		if(style != null) for(value in styles) if(value.toLowerCase() == style.toLowerCase()) return value;
		return 'Psych';
	}

	public static function position(style:String, side:Int, lane:Int, width:Float, height:Float, down:Bool, middle:Bool, keyCount:Int = 4):{x:Float, y:Float}
	{
		if(keyCount != 4)
		{
			var pitch = spacing * MultiKey.scale(keyCount);
			var center = width * (middle && side == 1 ? 0.5 : side == 0 ? 0.25 : 0.75);
			var x = center - pitch * keyCount / 2 + pitch * lane;
			if(middle && side == 0)
					x = lane < Math.ceil(keyCount/2) ? 24 + lane*pitch*0.7 : width-24-109.2*MultiKey.scale(keyCount)-(keyCount-1-lane)*pitch*0.7;
			return {x:x,y:down ? height-50-109.2*MultiKey.scale(keyCount) : (normalize(style)=='Jasper'?64:50)};
		}
		style = normalize(style);
		var x:Float = switch(style) {
			case 'Jasper': width * (side == 0 ? 0.27 : 0.73) - (spacing * 3 + 109.2) / 2;
			case 'Kade': 110 + (side == 0 ? 20 : 0) + width / 2 * side;
			case 'Codename': width * (side == 0 ? 0.25 : 0.75) - spacing * 2;
			// H-Slice centers the actual four-lane sprite bounds inside each half.
			case 'H-Slice+JS': width * (side == 0 ? 0.25 : 0.75) - (spacing * 3 + 109.2) / 2;
			// V-Slice's root inset is 48, with -0.275 * 104 and atlas trim padding.
			case 'V-Slice': 48 - 0.275 * 104 + (lane == 2 ? 38 : 37) * noteScale + width / 2 * side;
			default: 92 + width / 2 * side;
		};
		var y:Float = down ? height - (style == 'Kade' ? 165 : 150) : 50;
		if(style == 'Jasper') y = down ? height - 170 : 64;
		if(style == 'V-Slice')
		{
			var trimY = [38, 37, 38, 40][lane];
			y = down ? height - 24 - 236 * noteScale + trimY * noteScale : 24 + trimY * noteScale;
		}
		if(style == 'Codename' && down) y = height - 50 - 112;
		if(middle)
		{
			if(side == 1) x = switch(style) {
				case 'Psych', 'JS Engine': width / 2 - 228;
				case 'Jasper', 'H-Slice+JS': width / 2 - (spacing * 3 + 109.2) / 2;
				case 'Kade': width / 4 + 110;
				default: (width - spacing * 4) / 2;
			};
			else x = (style == 'Jasper' || style == 'H-Slice+JS') ? width / 4 - (spacing * 3 + 109.2) / 2 + (lane > 1 ? width / 2 : 0) : 82 + (lane > 1 ? width / 2 + 25 : 0);
		}
		return {x: x + spacing * lane, y: y};
	}

	public static function opponentAlpha(style:String, middle:Bool, visible:Bool):Float
	{
		if(!visible) return 0;
		if(!middle) return 1;
		return switch(normalize(style)) {case 'Kade', 'Codename': 0; default: 0.35;};
	}
}
