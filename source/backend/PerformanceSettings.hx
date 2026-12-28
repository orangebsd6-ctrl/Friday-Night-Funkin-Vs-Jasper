package backend;

/** Rendering, preview and cache budgets; note judgement and audio timing stay independent. */
class PerformanceSettings
{
 public static final splashLimits = ['Off','4','8','16','32','Unlimited'];
 public static final splashRates = ['10','20','30','60','Unlimited'];
 public static function splashInterval():Float
 {
  var rate = parsePositive(ClientPrefs.data.splashRate, 0);
  return rate > 0 ? 1.0 / rate : 0;
 }
 public static function noteSpawnLead():Int return bounded(ClientPrefs.data.noteSpawnLead,1000,5000,2000);
 public static function cleanupInterval():Int return bounded(ClientPrefs.data.cacheCleanupInterval,1,30,5);
 static function bounded(value:Float,min:Int,max:Int,fallback:Int):Int
  return Math.isFinite(value) ? Std.int(FlxMath.bound(value,min,max)) : fallback;
 public static final popupRates = ['5','10','20','30','60','Unlimited'];
 public static final terrainQualities = ['Auto','Low','Medium','High'];
 public static function splashLimit():Int
  return ClientPrefs.data.noteSplashLimit == 'Off' ? 0 : ClientPrefs.data.noteSplashLimit == 'Unlimited' ? -1 : parsePositive(ClientPrefs.data.noteSplashLimit, -1);
 public static function popupInterval():Float
 {
  var rate = parsePositive(ClientPrefs.data.popupRate, 0);
  return rate > 0 ? 1.0 / rate : 0;
 }
 static function parsePositive(value:String,fallback:Int):Int
 {
  var number = Std.parseInt(value);
  return number != null && number > 0 ? number : fallback;
 }
 public static function terrainWidth(framerate:Int):Float
 {
  return switch(ClientPrefs.data.terrainQuality) {
   case 'Low':240.;case 'Medium':400.;case 'High':640.;
   default:Math.max(320,640*Math.min(1,Math.sqrt(60/Math.max(1,framerate))));
  };
 }
 public static function normalize():Void
 {
  if(!splashLimits.contains(ClientPrefs.data.noteSplashLimit)) ClientPrefs.data.noteSplashLimit = 'Unlimited';
  if(!splashRates.contains(ClientPrefs.data.splashRate)) ClientPrefs.data.splashRate = 'Unlimited';
  ClientPrefs.data.noteSpawnLead = noteSpawnLead();
  ClientPrefs.data.cacheCleanupInterval = cleanupInterval();
  if(!popupRates.contains(ClientPrefs.data.popupRate)) ClientPrefs.data.popupRate = 'Unlimited';
  if(!terrainQualities.contains(ClientPrefs.data.terrainQuality)) ClientPrefs.data.terrainQuality = 'Auto';
  ClientPrefs.data.fpsCounterRefresh = Std.int(FlxMath.bound(ClientPrefs.data.fpsCounterRefresh,50,1000));
 }
}
