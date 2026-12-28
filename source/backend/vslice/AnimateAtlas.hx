package backend.vslice;

class AnimateAtlas
{
	// Newer Animate exports store 2D matrices as [a, b, c, d, tx, ty].
	public static function normalizeMatrices(value:Dynamic):Void
	{
		if(value == null) return;
		if(Std.isOfType(value, Array))
		{
			for(child in (cast value:Array<Dynamic>)) normalizeMatrices(child);
			return;
		}
		if(!Reflect.isObject(value) || Std.isOfType(value, String)) return;
		var matrix:Dynamic = Reflect.field(value, 'MX');
		if(Std.isOfType(matrix, Array) && (cast matrix:Array<Dynamic>).length == 6 && !Reflect.hasField(value, 'M3D'))
			Reflect.setField(value, 'M3D', [matrix[0], matrix[1], 0, 0, matrix[2], matrix[3], 0, 0,
				0, 0, 1, 0, matrix[4], matrix[5], 0, 1]);
		for(field in Reflect.fields(value))
			if(field != 'MX' && field != 'M3D') normalizeMatrices(Reflect.field(value, field));
	}
}
