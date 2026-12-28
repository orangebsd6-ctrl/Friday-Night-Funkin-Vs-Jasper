package backend;

import objects.Character;

/** Offsets are removed before scripts run, so animation never accumulates drift. */
class CharacterFloat
{
	var entries:Array<FloatMotion> = [];
	public function new() {}
	public function set(actor:Character, enabled:Bool = true, height:Float = 35, speed:Float = 1, width:Float = 20):Bool
	{
		if(actor == null || !Math.isFinite(height) || !Math.isFinite(speed) || !Math.isFinite(width)) return false;
		for(entry in entries.copy()) if(entry.actor == actor) {entry.removeOffset(); entries.remove(entry);}
		if(enabled) entries.push(new FloatMotion(actor, Math.min(2000, Math.abs(height)), Math.max(0, Math.min(20, speed)), Math.min(2000, Math.abs(width))));
		return true;
	}
	public function beforeUpdate():Void {for(entry in entries) entry.removeOffset();}
	public function update(elapsed:Float):Void
	{
		for(entry in entries.copy())
		{
			if(entry.actor == null || !entry.actor.exists) {entries.remove(entry); continue;}
			entry.time += Math.max(0, elapsed) * entry.speed;
			entry.dx = Math.sin(entry.time * 1.3) * entry.width;
			entry.dy = -Math.sin(entry.time * 2) * entry.height;
			entry.actor.x += entry.dx; entry.actor.y += entry.dy; entry.applied = true;
		}
	}
	public function turnFocus(player:Bool, primary:Character, support:Character):Character
	{
		for(entry in entries) if(entry.actor!=support && entry.actor!=null && entry.actor.exists && entry.actor.visible && entry.actor.alpha>0
			&& entry.actor.isPlayer==player && entry.actor.getAnimationName().startsWith('sing'))return entry.actor;
		return primary;
	}
	public function contains(actor:Character):Bool {for(entry in entries) if(entry.actor == actor) return true; return false;}
	public function clear():Void {beforeUpdate(); entries = [];}
}

private class FloatMotion
{
	public var actor:Character;
	public var height:Float;
	public var speed:Float;
	public var width:Float;
	public var time:Float = 0;
	public var dx:Float = 0;
	public var dy:Float = 0;
	public var applied:Bool = false;
	public function new(actor:Character, height:Float, speed:Float, width:Float) {this.actor=actor;this.height=height;this.speed=speed;this.width=width;}
	public function removeOffset():Void
	{
		if(applied && actor != null && actor.exists) {actor.x -= dx; actor.y -= dy;}
		applied = false; dx = dy = 0;
	}
}
