package backend.ui;

/** Codename's default ComboRating thresholds, using Jasper's accuracy value. */
class AccuracyRank
{
	public static function forever(accuracy:Float):String
	{
		if(!Math.isFinite(accuracy) || accuracy<0)return 'N/A';
		var result='F';var thresholds=[.65,.7,.75,.8,.85,.9,.95,1.];var names=['F','E','D','C','B','A','S','S+'];
		for(i in 0...thresholds.length)if(accuracy>=thresholds[i])result=names[i];return result;
	}
	public static function codename(accuracy:Float):{name:String, color:FlxColor}
	{
		if(!Math.isFinite(accuracy) || accuracy < 0) return {name:'N/A', color:0xFF888888};
		var thresholds = [0., .5, .7, .8, .85, .9, .95, 1.];
		var names = ['F', 'E', 'D', 'C', 'B', 'A', 'S', 'S++'];
		var colors:Array<FlxColor> = [0xFFFF4444,0xFFFF8844,0xFFFFAA44,0xFFFFFF44,0xFFAAFF44,0xFF88FF44,0xFF44FFFF,0xFF44FFFF];
		var index = 0;
		for(i in 0...thresholds.length) if(accuracy >= thresholds[i]) index = i;
		return {name:names[index], color:colors[index]};
	}
}
