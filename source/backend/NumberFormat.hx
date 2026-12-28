package backend;

class NumberFormat
{
	static final integerPattern:EReg = ~/^[0-9]+$/;

	/** Group the integer part without changing the underlying numeric value. */
	public static function group(text:String, enabled:Bool):String
	{
		if(!enabled || text == null) return text;
		var start = text.charAt(0) == '-' || text.charAt(0) == '+' ? 1 : 0;
		var end = text.indexOf('.');
		if(end < 0) end = text.length;
		var integer = text.substring(start, end);
		if(integer.length <= 3 || !integerPattern.match(integer)) return text;
		var result = new StringBuf();
		result.add(text.substr(0, start));
		for(i in 0...integer.length)
		{
			if(i > 0 && (integer.length - i) % 3 == 0) result.add(',');
			result.addChar(integer.charCodeAt(i));
		}
		result.add(text.substr(end));
		return result.toString();
	}
}
