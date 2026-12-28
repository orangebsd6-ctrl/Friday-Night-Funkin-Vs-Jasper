package backend;

/** Optional two-second reserve above the normal full-health value. */
class Overheal
{
	public var grace(default, null):Float = 0;
	public function new() {}
	public function changed(previous:Float, next:Float, full:Float):Void
	{
		if(next <= full) grace = 0;
		else if(next > previous) grace = 2;
	}
	public function update(value:Float, elapsed:Float, full:Float, enabled:Bool):Float
	{
		if(!enabled || value <= full) {grace = 0; return Math.min(value, full);}
		value = Math.min(value, full * 2);
		var remaining = Math.max(0, elapsed);
		var held = Math.min(grace, remaining);
		grace -= held; remaining -= held;
		// Drain 15 percentage points of the normal health bar per second.
		return Math.max(full, value - remaining * full * 0.15);
	}
}
