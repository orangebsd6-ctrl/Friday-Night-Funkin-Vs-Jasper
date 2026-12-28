package debug;

typedef CollectionResult = {
	var reclaimedBytes:Float;
	var heapBefore:Float;
	var heapAfter:Float;
	var processBytes:Float;
	var releasedAssets:Int;
};

#if (cpp && windows)
@:cppFileCode('
#include <windows.h>
#include <psapi.h>
#pragma comment(lib, "Psapi.lib")
static double jasperProcessMemoryBytes() {
    PROCESS_MEMORY_COUNTERS counters;
    counters.cb = sizeof(counters);
    return GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters)) ? (double)counters.WorkingSetSize : -1.0;
}
')
#end
class MemoryMonitor
{
	static inline var LIMIT:Float = 2.0 * 1024 * 1024 * 1024;
	static inline var COLLECTION_COOLDOWN:Float = 60;
	static var nextCheck:Float = 0;
	static var nextCollection:Float = 0;
	static var sampledBytes:Float = 0;
	static var tracker:MemoryMonitor = new MemoryMonitor();
	public var bytes(get, never):Float;
	inline function get_bytes():Float return sampledBytes;

	public function new() {}
	public static function poll():Void tracker.update(haxe.Timer.stamp());

	public function update(now:Float):Void
	{
		if(now < nextCheck) return;
		nextCheck = now + backend.PerformanceSettings.cleanupInterval();
		backend.Paths.trimAssetCache();
		sampledBytes = readBytes();
		if(shouldCollect(sampledBytes, now))
			collect();
	}

	static function shouldCollect(memoryBytes:Float, now:Float):Bool
		return backend.ClientPrefs.data.gcMode == 'Automatic' && memoryBytes >= LIMIT && now >= nextCollection;

	/** Release idle cache entries, then collect unreachable objects. Active assets stay valid. */
	public static function collect():CollectionResult
	{
		var before = heapBytes();
		var released = backend.Paths.trimAssetCache(0);
		#if cpp
		cpp.vm.Gc.run(true);
		#else
		openfl.system.System.gc();
		#end
		var after = heapBytes();
		sampledBytes = readBytes();
		var now = haxe.Timer.stamp();
		nextCheck = now + backend.PerformanceSettings.cleanupInterval();
		nextCollection = now + COLLECTION_COOLDOWN;
		return {reclaimedBytes: Math.max(0, before - after), heapBefore: before, heapAfter: after, processBytes: sampledBytes, releasedAssets: released};
	}

	static function heapBytes():Float
	{
		#if cpp
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_CURRENT);
		#else
		return openfl.system.System.totalMemory;
		#end
	}
	public static function readBytes():Float
	{
		#if (cpp && windows)
		var workingSet:Float = untyped __cpp__('jasperProcessMemoryBytes()');
		if(workingSet >= 0) return workingSet;
		#end
		#if cpp
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_CURRENT);
		#else
		return openfl.system.System.totalMemory;
		#end
	}
	public static function format(bytes:Float):String
	{
		var megabytes = Math.max(0, bytes) / 1024 / 1024;
		if(megabytes >= 1024) return Std.string(Math.round(megabytes / 1024 * 100) / 100) + ' GB';
		return Std.string(Math.round(megabytes * 10) / 10) + ' MB';
	}
}
