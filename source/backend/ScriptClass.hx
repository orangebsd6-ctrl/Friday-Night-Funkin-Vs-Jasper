package backend;

/** Class names and preference paths used by older Psych mod scripts. */
class ScriptClass
{
	static var preferenceFields:Array<String>;
	static var staticFields:Array<String>;
	public static function resolve(name:String):Class<Dynamic>
	{
		if(name == null) return null;
		var resolved = Type.resolveClass(name);
		if(resolved != null) return resolved;
		return name == 'ClientPrefs' ? ClientPrefs : null;
	}

	public static function propertyPath(type:Dynamic, path:String):String
	{
		if(type != ClientPrefs || path == null || path.length == 0) return path;
		var root = path.split('.')[0].split('[')[0];
		if(root == 'globalAntialiasing') return 'data.antialiasing' + path.substr(root.length);
		// Preserve actual static APIs (data, keyBinds, saveSettings, etc.).
		if(preferenceFields == null) preferenceFields = Type.getInstanceFields(Type.getClass(ClientPrefs.data));
		if(staticFields == null) staticFields = Type.getClassFields(ClientPrefs);
		if(!staticFields.contains(root) && preferenceFields.contains(root)) return 'data.' + path;
		return path;
	}
}
