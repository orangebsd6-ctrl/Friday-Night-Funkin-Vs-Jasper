package backend;

import flixel.FlxState;
import states.ModState;

/** State scripts belong to the selected mod and live only as long as their state. */
class ModStates
{
	static var contexts:haxe.ds.ObjectMap<FlxState, StateScript> = new haxe.ds.ObjectMap();
	static var initialized:Bool = false;
	public static function init():Void
	{
		if(initialized) return;
		initialized = true;
		FlxG.signals.preStateCreate.add(attach);
		FlxG.signals.preStateSwitch.add(function() destroy(FlxG.state));
		FlxG.signals.postStateSwitch.add(function() {
			var context = contexts.get(FlxG.state);
			if(context != null) context.ready = true;
			call(FlxG.state, 'postCreate', [], 'onCreatePost');
			if(context != null) context.showError();
		});
		FlxG.signals.postUpdate.add(function() {
			if(FlxG.state.active && (FlxG.state.subState == null || FlxG.state.persistentUpdate))
				call(FlxG.state, 'postUpdate', [FlxG.elapsed], 'onUpdatePost');
		});
	}

	public static function find(mod:String, name:String):String
	{
		#if (MODS_ALLOWED && HSCRIPT_ALLOWED)
		if(mod == null || mod == '' || name == null) return null;
		name = name.replace('\\', '/');
		for(extension in ['.hx', '.hscript', '.hsc', '.hxs'])
			if(name.endsWith(extension)) name = name.substr(0, name.length - extension.length);
		if(name == '' || name.startsWith('/') || name.contains(':') || name.split('/').contains('..')) return null;
		var pack = Mods.getPack(mod);
		var folders = pack != null && pack.codenameStateScripts == false ? ['states/'] : ['states/', 'data/states/'];
		for(folder in folders)
			for(extension in ['hx', 'hscript', 'hsc', 'hxs'])
			{
				var path = Paths.mods(mod + '/' + folder + name + '.' + extension);
				if(FileSystem.exists(path) && !FileSystem.isDirectory(path)) return path;
			}
		#end
		return null;
	}

	public static function hasStates(mod:String):Bool
	{
		#if MODS_ALLOWED
		for(folder in ['states', 'data/states'])
		{
			var path = Paths.mods(mod + '/' + folder);
			if(FileSystem.exists(path) && FileSystem.isDirectory(path)) return true;
		}
		#end
		return false;
	}

	static function attach(owner:FlxState):Void
	{
		if(!Std.isOfType(owner, MusicBeatState)) return;
		var custom:ModState = Std.isOfType(owner, ModState) ? cast owner : null;
		var name = custom != null ? custom.scriptName : Type.getClassName(Type.getClass(owner)).split('.').pop();
		var path = find(Mods.currentModDirectory, name);
		if(path == null) return;
		var context = new StateScript(cast owner, path, custom == null ? null : custom.params);
		contexts.set(owner, context);
		context.load();
	}

	public static function call(owner:FlxState, name:String, ?args:Array<Dynamic>, ?alias:String):Dynamic
	{
		if(owner == null) return null;
		var context = contexts.get(owner);
		return context == null ? null : context.call(name, args == null ? [] : args, alias);
	}

	public static function destroy(owner:FlxState):Void
	{
		if(owner == null) return;
		var context = contexts.get(owner);
		if(context == null) return;
		context.call('destroy', [], 'onDestroy');
		contexts.remove(owner);
		context.destroy();
	}
}

@:access(crowplexus.iris.Iris)
private class StateScript
{
	var owner:MusicBeatState;
	var path:String;
	var params:Dynamic;
	var error:String;
	var errorShown:Bool = false;
	public var ready:Bool = false;
	#if HSCRIPT_ALLOWED var script:psychlua.HScript; #end
	public function new(owner:MusicBeatState, path:String, params:Dynamic)
	{
		this.owner = owner; this.path = path; this.params = params;
	}
	public function load():Void
	{
		#if HSCRIPT_ALLOWED
		try
		{
			script = new psychlua.HScript(null, path, null, true);
			var interp = new StateInterp(owner);
			interp.variables = script.interp.variables;
			script.interp = interp;
			script.set('this', owner); script.set('state', owner); script.set('parent', owner);
			script.set('params', params); script.set('controls', owner.controls);
			script.set('window', lime.app.Application.current.window);
			script.set('add', owner.add); script.set('insert', owner.insert); script.set('remove', owner.remove);
			script.set('ModState', ModState); script.set('MusicBeatState', MusicBeatState);
			script.set('TitleState', states.TitleState); script.set('MainMenuState', states.MainMenuState);
			script.set('FreeplayState', states.FreeplayState); script.set('OptionsState', options.OptionsState);
			script.set('switchState', function(name:String, ?params:Dynamic) MusicBeatState.switchState(new ModState(name, params)));
			script.set('debugPrint', function(value:Dynamic) trace(path + ': ' + Std.string(value)));
			script.execute();
			call('create', [], 'onCreate');
		}
		catch(e:Dynamic) fail(e);
		#end
	}
	public function call(name:String, args:Array<Dynamic>, ?alias:String):Dynamic
	{
		#if HSCRIPT_ALLOWED
		if(error != null || script == null) return null;
		if(!script.exists(name) && alias != null) name = alias;
		if(!script.exists(name)) return null;
		try {return Reflect.callMethod(null, script.get(name), args);} catch(e:Dynamic) fail(e);
		#end
		return null;
	}
	function fail(value:Dynamic):Void
	{
		error = path + ': ' + Std.string(value);
		trace('State script error: ' + error);
		if(ready) showError();
	}
	public function showError():Void
	{
		if(error == null || errorShown) return;
		errorShown = true;
		var text = new FlxText(12, FlxG.height - 100, FlxG.width - 24, 'STATE SCRIPT ERROR\n' + error, 16);
		text.setFormat(Paths.font('hslice-vcr.ttf'), 16, 0xFFFF7777, LEFT, OUTLINE, FlxColor.BLACK);
		text.scrollFactor.set(); owner.add(text);
	}
	public function destroy():Void
	{
		#if HSCRIPT_ALLOWED
		if(script != null) script.destroy(); script = null;
		#end
		owner = null; params = null;
	}
}

#if HSCRIPT_ALLOWED
/** Keep state-field assignments and script-local increments isolated from gameplay HScript. */
private class StateInterp extends psychlua.HScript.CustomInterp
{
	var fields:Array<String>;
	public function new(owner:MusicBeatState)
	{
		super(); parentInstance = owner; fields = Type.getInstanceFields(Type.getClass(owner));
	}
	function parentField(id:String):Bool
		return !locals.exists(id) && !variables.exists(id) && fields.contains(id);
	override function assign(left:crowplexus.hscript.Expr, right:crowplexus.hscript.Expr):Dynamic
	{
		switch(crowplexus.hscript.Tools.expr(left))
		{
			case EIdent(id) if(parentField(id)):
				var value = expr(right); Reflect.setProperty(parentInstance, id, value); return value;
			default: return super.assign(left, right);
		}
	}
	override function evalAssignOp(op, operation, left, right):Dynamic
	{
		switch(crowplexus.hscript.Tools.expr(left))
		{
			case EIdent(id) if(parentField(id)):
				var value = operation(Reflect.getProperty(parentInstance, id), expr(right));
				Reflect.setProperty(parentInstance, id, value); return value;
			default: return super.evalAssignOp(op, operation, left, right);
		}
	}
	override function increment(expression:crowplexus.hscript.Expr, prefix:Bool, delta:Int):Dynamic
	{
		switch(crowplexus.hscript.Tools.expr(expression))
		{
			case EIdent(id):
				var local = locals.get(id);
				if(local != null)
				{
					if(local.const == true) throw 'Cannot modify final variable ' + id;
					var value:Dynamic = local.r; local.r = value + delta;
					return prefix ? local.r : value;
				}
				if(parentField(id))
				{
					var value:Dynamic = Reflect.getProperty(parentInstance, id);
					Reflect.setProperty(parentInstance, id, value + delta);
					return prefix ? value + delta : value;
				}
			default:
		}
		return super.increment(expression, prefix, delta);
	}
}
#end
