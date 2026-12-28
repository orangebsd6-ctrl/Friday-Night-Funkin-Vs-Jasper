package backend;

typedef DenseRun = {
 var start:Float;
 var interval:Float;
 var count:Int;
 var lane:Int;
}

typedef DenseBatch = {
 var first:Float;
 var last:Float;
 var count:Int;
 var lane:Int;
}

/** Explicit Jasper chart data. A run describes real, equally spaced logical taps.
    Display groups are judged at their last tap; future taps are never hit early. */
class DenseNoteRuns
{
 public static inline var DISPLAY_WINDOW:Float = 10;
 public static function read(raw:Array<Dynamic>, columns:Int):Array<DenseRun>
 {
  var result:Array<DenseRun> = [];
  if(raw == null) return result;
  if(raw.length > 100000) throw 'Too many dense note runs.';
  var total:Float = 0;
  for(row in raw)
  {
   if(row == null || !Std.isOfType(row,Array) || row.length != 4) throw 'Dense runs need [startMs, intervalMs, count, lane].';
   for(value in (cast row:Array<Dynamic>))
    if(!Std.isOfType(value,Int) && !Std.isOfType(value,Float)) throw 'Dense run values must be numbers.';
   var start:Float = row[0], interval:Float = row[1], count:Float = row[2], lane:Float = row[3];
   if(!Math.isFinite(start) || start < 0 || !Math.isFinite(interval) || interval <= 0
    || !Math.isFinite(count) || count < 1 || count != Math.floor(count) || count > 10000000
    || !Math.isFinite(lane) || lane != Math.floor(lane) || lane < 0 || lane >= columns*2
    || start+(count-1)*interval > 86400000) throw 'Invalid dense note run.';
   total += count;
   if(total > 100000000) throw 'Dense chart exceeds 100 million logical taps.';
   result.push({start:start,interval:interval,count:Std.int(count),lane:Std.int(lane)});
  }
  return result;
 }
 public static function batches(runs:Array<DenseRun>):Array<DenseBatch>
 {
  var result:Array<DenseBatch> = [];
  for(run in runs)
  {
   var capacity = Std.int(Math.max(1,Math.floor(DISPLAY_WINDOW/run.interval)+1));
   var i = 0;
   while(i < run.count)
   {
    var count = Std.int(Math.min(capacity,run.count-i));
    result.push({first:run.start+i*run.interval,last:run.start+(i+count-1)*run.interval,count:count,lane:run.lane});
    if(result.length > 2000000) throw 'Dense chart exceeds the display-group budget.';
    i += count;
   }
  }
  return result;
 }
 public static function before(run:DenseRun, time:Float):Int
  return Std.int(Math.max(0,Math.min(run.count,Math.ceil((time-run.start)/run.interval-1e-9))));
}
