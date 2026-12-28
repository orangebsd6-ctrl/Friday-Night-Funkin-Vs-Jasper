package backend.friday64;

typedef GroundPoint = { var x:Float; var y:Float; var z:Float; }
typedef GroundTriangle = { var a:GroundPoint; var b:GroundPoint; var c:GroundPoint; var walkable:Bool; }
typedef GroundLocation = { var x:Float; var y:Float; var z:Float; var triangle:Int; }

class GroundPlacement
{
	public static function choose(triangles:Array<GroundTriangle>, halfWidth:Float, halfDepth:Float,
		?random:Void->Float, attempts:Int = 256, maxSlope:Float = 0.20, maxHeightDifference:Float = 40):Null<GroundLocation>
	{
		if(triangles == null || !finite(halfWidth) || !finite(halfDepth) || !finite(maxHeightDifference) || halfWidth < 0 || halfDepth < 0 || maxHeightDifference < 0 || attempts <= 0) return null;
		if(random == null) random = Math.random;
		var candidates:Array<{index:Int, area:Float}> = [];
		var total = 0.0;
		for(i in 0...triangles.length)
		{
			var t = triangles[i];
			if(!usable(t, maxSlope)) continue;
			var area = projectedArea(t);
			total += area;
			candidates.push({index:i, area:total});
		}
		if(total <= 0 || !finite(total)) return null;
		for(_ in 0...attempts)
		{
			var target = unit(random()) * total;
			var selected = candidates[candidates.length - 1].index;
			for(candidate in candidates) if(target < candidate.area) {selected = candidate.index; break;}
			var t = triangles[selected];
			var r1 = Math.sqrt(unit(random()));
			var r2 = unit(random());
			var wa = 1 - r1; var wb = r1 * (1 - r2); var wc = r1 * r2;
			var x = wa * t.a.x + wb * t.b.x + wc * t.c.x;
			var y = wa * t.a.y + wb * t.b.y + wc * t.c.y;
			var z = wa * t.a.z + wb * t.b.z + wc * t.c.z;
			var safe = true;
			for(gx in 0...5)
			{
				for(gz in 0...5)
				{
					var px = x + halfWidth * (gx - 2) / 2;
					var pz = z + halfDepth * (gz - 2) / 2;
					if(!supported(triangles, px, pz, y, maxSlope, maxHeightDifference)) {safe = false; break;}
				}
				if(!safe) break;
			}
			if(safe) return {x:x, y:y, z:z, triangle:selected};
		}
		return null;
	}

	static function supported(triangles:Array<GroundTriangle>, x:Float, z:Float, expectedY:Float, maxSlope:Float, tolerance:Float):Bool
	{
		var bestY = Math.NEGATIVE_INFINITY;
		var bestSafe = false;
		for(t in triangles)
		{
			if(!upward(t)) continue;
			var det = (t.b.z - t.c.z) * (t.a.x - t.c.x) + (t.c.x - t.b.x) * (t.a.z - t.c.z);
			var a = ((t.b.z - t.c.z) * (x - t.c.x) + (t.c.x - t.b.x) * (z - t.c.z)) / det;
			var b = ((t.c.z - t.a.z) * (x - t.c.x) + (t.a.x - t.c.x) * (z - t.c.z)) / det;
			var c = 1 - a - b;
			var y = a * t.a.y + b * t.b.y + c * t.c.y;
			if(a < -0.00001 || b < -0.00001 || c < -0.00001 || Math.abs(y - expectedY) > tolerance) continue;
			var safe = usable(t, maxSlope);
			if(y > bestY + 0.0001) {bestY = y; bestSafe = safe;}
			else if(Math.abs(y - bestY) <= 0.0001 && !safe) bestSafe = false;
		}
		return bestSafe;
	}

	static function usable(t:GroundTriangle, maxSlope:Float):Bool
	{
		if(!upward(t) || !t.walkable || !finite(maxSlope) || maxSlope < 0) return false;
		var ux = t.b.x - t.a.x; var uy = t.b.y - t.a.y; var uz = t.b.z - t.a.z;
		var vx = t.c.x - t.a.x; var vy = t.c.y - t.a.y; var vz = t.c.z - t.a.z;
		var nx = uy * vz - uz * vy; var ny = uz * vx - ux * vz; var nz = ux * vy - uy * vx;
		return ny > 0.0001 && Math.sqrt(nx * nx + nz * nz) <= ny * maxSlope;
	}
	static function upward(t:GroundTriangle):Bool
	{
		if(t == null || t.a == null || t.b == null || t.c == null) return false;
		for(p in [t.a, t.b, t.c]) if(!finite(p.x) || !finite(p.y) || !finite(p.z)) return false;
		return (t.b.z - t.a.z) * (t.c.x - t.a.x) - (t.b.x - t.a.x) * (t.c.z - t.a.z) > 0.0001;
	}
	static inline function projectedArea(t:GroundTriangle):Float
		return Math.abs((t.b.x - t.a.x) * (t.c.z - t.a.z) - (t.b.z - t.a.z) * (t.c.x - t.a.x)) / 2;
	static inline function finite(v:Float):Bool return Math.isFinite(v);
	static inline function unit(v:Float):Float return !finite(v) ? 0 : Math.max(0, Math.min(0.999999999999, v));
}
